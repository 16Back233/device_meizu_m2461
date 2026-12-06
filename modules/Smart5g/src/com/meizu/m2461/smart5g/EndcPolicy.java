package com.meizu.m2461.smart5g;

import java.util.ArrayDeque;

/** Flyme EN-DC traffic, temperature and switch protection defaults. */
final class EndcPolicy {
    static final long SAMPLE_MS = 2_000;
    private static final long LOW_TRAFFIC_DELAY_MS = 20_000;
    private static final long LOAD_HOLD_MS = 10_000;
    private static final long SWITCH_PROTECTION_MS = 300_000;
    private static final int SWITCH_PROTECTION_LIMIT = 5;
    private static final int BATTERY_TEMPERATURE_LIMIT = 450;
    private static final double ENABLE_KIB_PER_SECOND = 2048;
    private static final double HEAVY_LOAD_KIB_PER_SECOND = 200;

    private final ArrayDeque<Long> changes = new ArrayDeque<>();
    private long loadSince = -1;
    private long lowTrafficSince = -1;

    boolean shouldEnable(long now, boolean endcEnabled, boolean mobileDefault,
            boolean standaloneNr, boolean nrConnected, boolean disabledByPolicy,
            boolean performanceGame, boolean whitelistedApp, boolean cellProtected,
            int temperature, double kibPerSecond) {
        if (standaloneNr || (!nrConnected && !disabledByPolicy)) {
            clearSamples();
            return true;
        }
        while (!changes.isEmpty() && now - changes.peekFirst() >= SWITCH_PROTECTION_MS) {
            changes.removeFirst();
        }
        if (changes.size() > SWITCH_PROTECTION_LIMIT) {
            clearSamples();
            return true;
        }
        if (mobileDefault && kibPerSecond >= HEAVY_LOAD_KIB_PER_SECOND) {
            if (loadSince == -1) loadSince = now;
        } else {
            loadSince = -1;
        }
        boolean sustainedLoad = loadSince != -1 && now - loadSince >= LOAD_HOLD_MS;
        boolean highLoad = kibPerSecond >= ENABLE_KIB_PER_SECOND || sustainedLoad;
        boolean allowForLoad = mobileDefault && temperature <= BATTERY_TEMPERATURE_LIMIT
                && (performanceGame || highLoad);
        if (whitelistedApp || cellProtected || allowForLoad) {
            lowTrafficSince = -1;
            return true;
        }
        if (lowTrafficSince == -1) lowTrafficSince = now;
        return endcEnabled && now - lowTrafficSince < LOW_TRAFFIC_DELAY_MS;
    }

    void recordChange(long now) {
        changes.addLast(now);
    }

    void clearSamples() {
        loadSince = -1;
        lowTrafficSince = -1;
    }

    void reset() {
        clearSamples();
        changes.clear();
    }
}
