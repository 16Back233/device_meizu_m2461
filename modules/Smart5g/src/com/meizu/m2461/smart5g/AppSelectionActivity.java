package com.meizu.m2461.smart5g;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.ResolveInfo;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.SearchView;
import android.widget.TextView;

import java.text.Collator;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/** Picks launcher applications that can hold the default data slot's NSA secondary link. */
public final class AppSelectionActivity extends Activity {
    private record App(String packageName, String label) {
        @Override
        public String toString() {
            return label;
        }
    }

    private final List<App> apps = new ArrayList<>();
    private final List<App> visible = new ArrayList<>();
    private Set<String> selected;
    private ArrayAdapter<App> adapter;
    private ListView list;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setTitle(R.string.smart_5g_apps_title);
        selected = AppSelection.selected(this);

        Intent launcher = new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER);
        Set<String> seen = new HashSet<>();
        for (ResolveInfo resolve : getPackageManager().queryIntentActivities(launcher, 0)) {
            String packageName = resolve.activityInfo.packageName;
            if (seen.add(packageName)) {
                apps.add(new App(packageName, resolve.loadLabel(getPackageManager()).toString()));
            }
        }
        Collator labels = Collator.getInstance();
        apps.sort((left, right) -> labels.compare(left.label(), right.label()));

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setFitsSystemWindows(true);
        TextView description = new TextView(this);
        description.setText(R.string.smart_5g_apps_summary);
        int padding = Math.round(16 * getResources().getDisplayMetrics().density);
        description.setPadding(padding, padding, padding, padding / 2);
        root.addView(description);

        SearchView search = new SearchView(this);
        search.setIconifiedByDefault(false);
        search.setQueryHint(getString(R.string.smart_5g_apps_search));
        root.addView(search);

        list = new ListView(this);
        list.setChoiceMode(ListView.CHOICE_MODE_MULTIPLE);
        list.setSaveEnabled(false);
        root.addView(list, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));

        TextView empty = new TextView(this);
        empty.setText(R.string.smart_5g_apps_empty);
        empty.setPadding(padding, padding, padding, padding);
        root.addView(empty);
        list.setEmptyView(empty);
        adapter = new ArrayAdapter<>(this, android.R.layout.simple_list_item_multiple_choice,
                visible);
        list.setAdapter(adapter);
        list.setOnItemClickListener((parent, view, position, id) -> {
            String packageName = visible.get(position).packageName();
            if (list.isItemChecked(position)) {
                selected.add(packageName);
            } else {
                selected.remove(packageName);
            }
            AppSelection.preferences(this).edit()
                    .putStringSet(AppSelection.KEY_PACKAGES, new HashSet<>(selected)).apply();
        });

        search.setOnQueryTextListener(new SearchView.OnQueryTextListener() {
            @Override
            public boolean onQueryTextSubmit(String query) {
                search.clearFocus();
                return true;
            }

            @Override
            public boolean onQueryTextChange(String query) {
                filter(query);
                return true;
            }
        });
        setContentView(root);
        filter("");
        root.setFocusableInTouchMode(true);
        root.requestFocus();
    }

    private void filter(String query) {
        String key = query.trim().toLowerCase(Locale.ROOT);
        list.clearChoices();
        visible.clear();
        for (App app : apps) {
            if (app.label().toLowerCase(Locale.ROOT).contains(key)
                    || app.packageName().toLowerCase(Locale.ROOT).contains(key)) {
                visible.add(app);
            }
        }
        adapter.notifyDataSetChanged();
        for (int i = 0; i < visible.size(); i++) {
            if (selected.contains(visible.get(i).packageName())) list.setItemChecked(i, true);
        }
    }
}
