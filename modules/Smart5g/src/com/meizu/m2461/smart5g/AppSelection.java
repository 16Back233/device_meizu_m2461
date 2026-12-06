package com.meizu.m2461.smart5g;

import android.content.Context;
import android.content.SharedPreferences;

import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;

final class AppSelection {
    static final String KEY_PACKAGES = "packages";

    private AppSelection() {}

    static SharedPreferences preferences(Context context) {
        return context.createDeviceProtectedStorageContext()
                .getSharedPreferences("smart5g_apps", Context.MODE_PRIVATE);
    }

    static Set<String> selected(Context context) {
        Set<String> defaults = new HashSet<>(Arrays.asList(
                context.getResources().getStringArray(R.array.flyme_smart_5g_default_apps)));
        return new HashSet<>(preferences(context).getStringSet(KEY_PACKAGES, defaults));
    }
}
