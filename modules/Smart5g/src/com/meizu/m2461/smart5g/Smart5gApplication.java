package com.meizu.m2461.smart5g;

import android.app.ActivityTaskManager;
import android.app.Application;
import android.app.GameManager;
import android.app.KeyguardManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.database.ContentObserver;
import android.net.ConnectivityManager;
import android.net.NetworkCapabilities;
import android.net.TrafficStats;
import android.os.BatteryManager;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.os.RemoteException;
import android.os.SystemClock;
import android.os.UserHandle;
import android.provider.Settings;
import android.telephony.NetworkRegistrationInfo;
import android.telephony.ServiceState;
import android.telephony.SubscriptionManager;
import android.telephony.TelephonyManager;
import android.util.Log;

import com.qti.extphone.Client;
import com.qti.extphone.ExtPhoneCallbackBase;
import com.qti.extphone.ExtTelephonyManager;
import com.qti.extphone.ServiceCallback;
import com.qti.extphone.Status;
import com.qti.extphone.Token;

import java.util.Set;

/** Controls only the NSA secondary connection on the default mobile-data slot. */
public final class Smart5gApplication extends Application {
    private static final String TAG = "M2461Smart5g";
    private static final int NO_SLOT = SubscriptionManager.INVALID_SIM_SLOT_INDEX;
    private static final long RADIO_TIMEOUT_MS = 10_000;
    private static final long CELL_PROTECTION_MS = 20_000;
    private static final String ACTION_CELL_CHANGED = "com.meizu.m2461.smart5g.CELL_CHANGED";

    private final Handler handler = new Handler(Looper.getMainLooper());
    private final EndcPolicy policy = new EndcPolicy();
    private final Runnable tick = this::update;
    private ExtTelephonyManager radio;
    private TelephonyManager telephony;
    private ConnectivityManager connectivity;
    private GameManager games;
    private PowerManager power;
    private KeyguardManager keyguard;
    private Set<String> selectedApps = Set.of();
    private int changedCellSub = SubscriptionManager.INVALID_SUBSCRIPTION_ID;
    private long cellChangeTime = -1;
    private final SharedPreferences.OnSharedPreferenceChangeListener appSelectionListener =
            (preferences, key) -> {
                if (AppSelection.KEY_PACKAGES.equals(key)) {
                    selectedApps = AppSelection.selected(this);
                    schedule(0);
                }
            };
    private Client client;
    private Token pending;
    private Boolean requested;
    private Boolean enabled;
    private int slot = NO_SLOT;
    private int batteryTemperature;
    private long nextConnectionAttempt;
    private long requestTime;
    private long lastSampleTime;
    private long lastBytes = TrafficStats.UNSUPPORTED;
    private boolean disabledByPolicy;

    private final ServiceCallback connection = new ServiceCallback() {
        @Override
        public void onConnected() {
            handler.post(() -> {
                try {
                    client = radio.registerCallback(getPackageName(), callbacks);
                } catch (RuntimeException error) {
                    Log.w(TAG, "Could not register QTI callback", error);
                    client = null;
                }
                if (client != null) schedule(0);
            });
        }

        @Override
        public void onDisconnected() {
            handler.post(() -> {
                client = null;
                pending = null;
                enabled = null;
                schedule(EndcPolicy.SAMPLE_MS);
            });
        }
    };

    private final ExtPhoneCallbackBase callbacks = new ExtPhoneCallbackBase() {
        @Override
        public void onEndcStatus(int reportedSlot, Token token, Status status, boolean value) {
            handler.post(() -> complete(reportedSlot, token, status, value, false));
        }

        @Override
        public void onEnableEndc(int reportedSlot, Token token, Status status) {
            handler.post(() -> complete(reportedSlot, token, status, requested, true));
        }
    };

    @Override
    public void onCreate() {
        super.onCreate();
        if (UserHandle.myUserId() != UserHandle.USER_SYSTEM) return;
        radio = ExtTelephonyManager.getInstance(this);
        telephony = getSystemService(TelephonyManager.class);
        connectivity = getSystemService(ConnectivityManager.class);
        games = getSystemService(GameManager.class);
        power = getSystemService(PowerManager.class);
        keyguard = getSystemService(KeyguardManager.class);
        selectedApps = AppSelection.selected(this);
        AppSelection.preferences(this).registerOnSharedPreferenceChangeListener(appSelectionListener);
        registerReceiver(new BroadcastReceiver() {
            @Override
            public void onReceive(Context context, Intent intent) {
                int subId = intent.getIntExtra("subscription_id",
                        SubscriptionManager.INVALID_SUBSCRIPTION_ID);
                long event = intent.getLongExtra("elapsed_time", -1);
                long now = SystemClock.elapsedRealtime();
                if (subId == SubscriptionManager.getDefaultDataSubscriptionId()
                        && event >= 0 && event <= now && now - event < CELL_PROTECTION_MS) {
                    changedCellSub = subId;
                    cellChangeTime = event;
                    schedule(0);
                }
            }
        }, new IntentFilter(ACTION_CELL_CHANGED), Context.RECEIVER_NOT_EXPORTED);
        getContentResolver().registerContentObserver(Settings.System.CONTENT_URI, true,
                new ContentObserver(handler) {
                    @Override
                    public void onChange(boolean selfChange, android.net.Uri uri) {
                        String key = uri == null ? null : uri.getLastPathSegment();
                        if (key != null && key.startsWith(Settings.System.SMART_5G)) schedule(0);
                    }
                });
        IntentFilter filter = new IntentFilter(Intent.ACTION_BATTERY_CHANGED);
        filter.addAction(TelephonyManager.ACTION_DEFAULT_DATA_SUBSCRIPTION_CHANGED);
        registerReceiver(new BroadcastReceiver() {
            @Override
            public void onReceive(Context context, Intent intent) {
                if (Intent.ACTION_BATTERY_CHANGED.equals(intent.getAction())) {
                    batteryTemperature = intent.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0);
                } else {
                    schedule(0);
                }
            }
        }, filter, Context.RECEIVER_EXPORTED);
        schedule(0);
    }

    private void schedule(long delay) {
        handler.removeCallbacks(tick);
        handler.postDelayed(tick, delay);
    }

    private void update() {
        int subId = SubscriptionManager.getDefaultDataSubscriptionId();
        int dataSlot = SubscriptionManager.getSlotIndex(subId);
        boolean usePolicy = SubscriptionManager.isValidSlotIndex(dataSlot)
                && Settings.System.getInt(getContentResolver(), Settings.System.SMART_5G + subId,
                        0) == 1;
        int desiredSlot = usePolicy ? dataSlot : NO_SLOT;

        long now = SystemClock.elapsedRealtime();
        if (pending != null && now - requestTime >= RADIO_TIMEOUT_MS) {
            Log.w(TAG, "QTI EN-DC request expired on slot " + slot);
            pending = null;
            enabled = null;
        }
        if (pending != null) {
            schedule(EndcPolicy.SAMPLE_MS);
            return;
        }
        if (slot != desiredSlot) {
            if (disabledByPolicy && !Boolean.TRUE.equals(enabled)
                    && SubscriptionManager.isValidSlotIndex(slot)
                    && SubscriptionManager.isValidSubscriptionId(
                            SubscriptionManager.getSubscriptionId(slot))) {
                schedule(EndcPolicy.SAMPLE_MS);
                if (ensureRadio(now)) setEndc(true, now);
                return;
            }
            slot = desiredSlot;
            enabled = null;
            disabledByPolicy = false;
            lastBytes = TrafficStats.UNSUPPORTED;
            policy.reset();
        }
        if (!usePolicy) return;

        schedule(EndcPolicy.SAMPLE_MS);
        if (!ensureRadio(now)) return;
        if (enabled == null) {
            queryEndc(now);
            return;
        }

        try {
            NetworkCapabilities caps = connectivity.getNetworkCapabilities(
                    connectivity.getActiveNetwork());
            boolean mobileDefault = caps != null
                    && caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR);
            TelephonyManager dataPhone = telephony.createForSubscriptionId(subId);
            long userNetworkTypes = dataPhone.getAllowedNetworkTypesForReason(
                    TelephonyManager.ALLOWED_NETWORK_TYPES_REASON_USER);
            if ((userNetworkTypes & TelephonyManager.NETWORK_TYPE_BITMASK_NR) == 0) {
                policy.clearSamples();
                return;
            }
            ServiceState state = dataPhone.getServiceState();
            if (state == null) return;
            boolean standaloneNr = state.getDataNetworkType() == TelephonyManager.NETWORK_TYPE_NR;
            boolean nrConnected = state.getNrState() == NetworkRegistrationInfo.NR_STATE_CONNECTED;
            String foreground = foregroundPackage();
            boolean whitelisted = foreground != null && selectedApps.contains(foreground);
            boolean game = isPerformanceGame(foreground);
            boolean cellProtected = changedCellSub == subId && cellChangeTime >= 0
                    && now - cellChangeTime < CELL_PROTECTION_MS;
            double rate = sampleTraffic(now);
            if (mobileDefault && rate < 0
                    && !(standaloneNr || game || whitelisted || cellProtected)) return;
            boolean target = policy.shouldEnable(now, enabled, mobileDefault, standaloneNr,
                    nrConnected, disabledByPolicy, game, whitelisted, cellProtected,
                    batteryTemperature, rate);
            if (enabled != target) setEndc(target, now);
        } catch (RuntimeException error) {
            Log.w(TAG, "Could not evaluate EN-DC policy", error);
        }
    }

    private boolean isPerformanceGame(String packageName) {
        if (packageName == null || games == null) return false;
        try {
            return games.getGameMode(packageName) == GameManager.GAME_MODE_PERFORMANCE;
        } catch (RuntimeException error) {
            Log.w(TAG, "Could not read the foreground application's game mode", error);
            return false;
        }
    }

    private String foregroundPackage() {
        if (!power.isInteractive() || keyguard.isKeyguardLocked()) return null;
        try {
            ActivityTaskManager.RootTaskInfo task =
                    ActivityTaskManager.getService().getFocusedRootTaskInfo();
            return task == null || task.userId != UserHandle.USER_SYSTEM || task.topActivity == null
                    ? null : task.topActivity.getPackageName();
        } catch (RemoteException | SecurityException error) {
            Log.w(TAG, "Could not identify the foreground application", error);
            return null;
        }
    }

    private boolean ensureRadio(long now) {
        if (client != null) return true;
        if (now >= nextConnectionAttempt) {
            nextConnectionAttempt = now + RADIO_TIMEOUT_MS;
            try {
                radio.connectService(connection);
            } catch (RuntimeException error) {
                Log.w(TAG, "QTI phone service unavailable", error);
            }
        }
        return false;
    }

    private void queryEndc(long now) {
        try {
            requested = null;
            pending = radio.queryEndcStatus(slot, client);
            requestTime = now;
        } catch (RuntimeException error) {
            Log.w(TAG, "QTI EN-DC status request failed", error);
        }
    }

    private void setEndc(boolean value, long now) {
        try {
            requested = value;
            pending = radio.enableEndc(slot, value, client);
            requestTime = now;
            if (pending != null) Log.i(TAG, "Requested EN-DC=" + value + " on slot " + slot);
        } catch (RuntimeException error) {
            Log.w(TAG, "QTI EN-DC change failed", error);
        }
    }

    private void complete(int reportedSlot, Token token, Status status, Boolean value,
            boolean change) {
        if (reportedSlot != slot || pending == null || token == null
                || pending.get() != token.get() || change != (requested != null)) {
            return;
        }
        pending = null;
        if (status != null && status.get() == Status.SUCCESS && value != null) {
            enabled = value;
            if (change) {
                disabledByPolicy = !value;
                policy.recordChange(SystemClock.elapsedRealtime());
                Log.i(TAG, "Confirmed EN-DC=" + value + " on slot " + slot);
            }
        } else {
            enabled = null;
            Log.w(TAG, "EN-DC request rejected on slot " + slot);
        }
        schedule(EndcPolicy.SAMPLE_MS);
    }

    private double sampleTraffic(long now) {
        long rx = TrafficStats.getMobileRxBytes();
        long tx = TrafficStats.getMobileTxBytes();
        if (rx == TrafficStats.UNSUPPORTED || tx == TrafficStats.UNSUPPORTED) {
            lastBytes = TrafficStats.UNSUPPORTED;
            return -1;
        }
        long bytes = rx + tx;
        double rate = lastBytes >= 0 && bytes >= lastBytes && now > lastSampleTime
                ? (bytes - lastBytes) * 1000.0 / (now - lastSampleTime) / 1024.0 : -1;
        lastBytes = bytes;
        lastSampleTime = now;
        return rate;
    }
}
