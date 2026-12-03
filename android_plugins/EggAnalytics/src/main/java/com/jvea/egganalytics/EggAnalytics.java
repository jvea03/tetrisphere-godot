package com.jvea.egganalytics;

import android.app.Activity;
import android.app.Application;
import android.content.Context;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.provider.Settings;
import android.util.Log;
import android.view.Choreographer;
import android.view.View;

import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.analytics.FirebaseAnalytics;

import org.godotengine.godot.Dictionary;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.lang.ref.WeakReference;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * Firebase Analytics: first opens and a few game events (scripts/meta/analytics.gd),
 * which Google Ads imports as conversions, so the install campaign can aim at
 * players who actually play. There is no google-services.json (the Gradle
 * build template stays as Godot installs it): the project's IDs are string
 * resources (res/values/firebase.xml), which Analytics itself needs, and
 * start() initializes Firebase with them if it isn't already. Google's test
 * devices and emulators report nothing (testDevice).
 */
public class EggAnalytics extends GodotPlugin {
    private static final String TAG = "EggAnalytics";
    private FirebaseAnalytics analytics;

    public EggAnalytics(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "EggAnalytics";
    }

    /**
     * Google's automated test phones and Android emulators, which aren't
     * players: Test Lab (Play's pre-launch report) sets "firebase.test.lab";
     * the "OnePlus8Pro" machines that try each new version call themselves
     * that (a real OnePlus 8 Pro is "IN20..."); "sdk_gphone..." is the
     * Android emulator.
     */
    private static boolean testDevice(Context c) {
        return "true".equals(Settings.System.getString(c.getContentResolver(), "firebase.test.lab"))
                || "OnePlus8Pro".equals(Build.MODEL)
                || (Build.MODEL != null && Build.MODEL.startsWith("sdk_gphone"));
    }

    /** For the game, which then sends nothing to anyone (scripts/meta/analytics.gd). */
    @UsedByGodot
    public boolean isTestDevice() {
        Activity a = getActivity();
        return a != null && testDevice(a);
    }

    /**
     * Firebase sends its own first_open and sessions without the game asking,
     * so a test device is switched off here, as the app opens.
     */
    @Override
    public View onMainCreate(Activity activity) {
        if (testDevice(activity)) {
            FirebaseAnalytics.getInstance(activity.getApplicationContext()).setAnalyticsCollectionEnabled(false);
        }
        return super.onMainCreate(activity);
    }

    @UsedByGodot
    public void start(String apiKey, String appId, String projectId, String senderId) {
        Activity a = getActivity();
        if (a == null || analytics != null) return;
        Context c = a.getApplicationContext();
        if (FirebaseApp.getApps(c).isEmpty()) {
            FirebaseOptions o = new FirebaseOptions.Builder()
                    .setApiKey(apiKey)
                    .setApplicationId(appId)
                    .setProjectId(projectId)
                    .setGcmSenderId(senderId)
                    .build();
            FirebaseApp.initializeApp(c, o);
        }
        analytics = FirebaseAnalytics.getInstance(c);
    }

    @UsedByGodot
    public void logEvent(String name, Dictionary params) {
        if (analytics == null) return;
        Bundle b = new Bundle();
        for (Map.Entry<String, Object> e : params.entrySet()) {
            Object v = e.getValue();
            if (v instanceof Integer || v instanceof Long) b.putLong(e.getKey(), ((Number) v).longValue());
            else if (v instanceof Number) b.putDouble(e.getKey(), ((Number) v).doubleValue());
            else if (v instanceof Boolean) b.putLong(e.getKey(), ((Boolean) v) ? 1 : 0);
            else b.putString(e.getKey(), String.valueOf(v));
        }
        analytics.logEvent(name, b);
    }

    /**
     * The Meta (Facebook) SDK, for Meta app-install ads. The manifest does not
     * start it (AutoInitEnabled, AutoLogAppEvents and advertiser-id collection
     * are false, and FacebookInitProvider is removed: addons/EggMeta). Only
     * this method does, and only while the player's analytics are allowed
     * (consent in the UK/EEA/Switzerland, the Settings switch everywhere:
     * scripts/meta/analytics.gd sync_meta).
     *
     * Returns immediately. On true, initialization runs after the next frame
     * and off the main thread (sdkInitialize reads files and loads gatekeepers;
     * doing that on the main thread at process start is the startup ANR).
     * Once it finishes, the install and the app activation are still logged.
     * On false it stops logging and stops reading the advertising ID (the SDK
     * can't be un-started, but nothing more is sent). Builds without the Meta
     * SDK (no IDs set) do nothing.
     */
    @UsedByGodot
    public void setMeta(boolean on) {
        try {
            Meta.set(this, on);
        } catch (Throwable t) {
            // no Meta SDK in this build
        }
    }

    /**
     * A game event for Meta (scripts/meta/analytics.gd meta_event_for): the
     * first lesson, levels 5/10/20 and valuable_player, with Meta's standard
     * names where there is one. Only called while Meta is on (setMeta(true)).
     * If the deferred init has not finished, the event is held and written
     * once it has, so a call in the same turn as setMeta is not dropped.
     * Quietly does nothing in a build without the Meta SDK.
     */
    @UsedByGodot
    public void logMetaEvent(String name, Dictionary params) {
        Activity a = getActivity();
        if (a == null) return;
        try {
            Bundle b = new Bundle();
            for (Map.Entry<String, Object> e : params.entrySet()) {
                Object v = e.getValue();
                if (v instanceof Integer || v instanceof Long) b.putLong(e.getKey(), ((Number) v).longValue());
                else if (v instanceof Number) b.putDouble(e.getKey(), ((Number) v).doubleValue());
                else b.putString(e.getKey(), String.valueOf(v));
            }
            Meta.offer(a.getApplicationContext(), name, b);
        } catch (Throwable t) {
            // no Meta SDK in this build
        }
    }

    private Context context() {
        Activity a = getActivity();
        return a != null ? a.getApplicationContext() : null;
    }

    /**
     * Own class, so a build without the Meta SDK never loads the Facebook
     * classes until setMeta / logMetaEvent actually runs.
     */
    private static final class Meta {
        static final Handler MAIN = new Handler(Looper.getMainLooper());
        static final ExecutorService BG = Executors.newSingleThreadExecutor(r -> {
            Thread t = new Thread(r, "egg-meta");
            t.setDaemon(true);
            return t;
        });

        /** Consent. Set on the caller thread; the SDK work follows later. */
        static volatile boolean enabled = false;
        /** sdkInitialize has finished and install/activate have been requested. */
        static volatile boolean ready = false;
        static final AtomicBoolean scheduled = new AtomicBoolean(false);
        static final AtomicBoolean started = new AtomicBoolean(false);
        static final List<Pending> pending = new ArrayList<>();
        static WeakReference<EggAnalytics> pluginRef = new WeakReference<>(null);

        static void set(EggAnalytics plugin, boolean on) {
            pluginRef = new WeakReference<>(plugin);
            enabled = on;
            if (!on) {
                synchronized (pending) {
                    pending.clear();
                }
                if (started.get()) {
                    BG.execute(Meta::disable);
                }
                return;
            }
            if (ready) {
                Context app = plugin.context();
                if (app != null) BG.execute(() -> enableLogging(app));
                return;
            }
            if (scheduled.compareAndSet(false, true)) {
                Log.i(TAG, "Meta SDK init deferred until after the next frame");
                afterFrame(plugin, 0);
            }
        }

        /** Same Bundle the game built. Held until init finishes, then logged as before. */
        static void offer(Context context, String name, Bundle params) {
            if (context == null || name == null || name.isEmpty()) return;
            synchronized (pending) {
                if (!ready) {
                    if (enabled) pending.add(new Pending(context, name, params));
                    return;
                }
            }
            log(context, name, params);
        }

        /** One frame later, so the first presented frame is not waiting on the SDK. */
        static void afterFrame(EggAnalytics plugin, int attempt) {
            MAIN.post(() -> {
                if (!enabled) {
                    scheduled.set(false);
                    return;
                }
                Runnable go = () -> {
                    if (!enabled) {
                        scheduled.set(false);
                        return;
                    }
                    Context ctx = plugin.context();
                    if (ctx == null) {
                        if (attempt < 120) afterFrame(plugin, attempt + 1);
                        else {
                            scheduled.set(false);
                            Log.w(TAG, "Meta SDK init skipped: no activity");
                        }
                        return;
                    }
                    BG.execute(() -> init(plugin, ctx));
                };
                try {
                    Choreographer.getInstance().postFrameCallback(frameTimeNanos -> go.run());
                } catch (Throwable t) {
                    go.run();
                }
            });
        }

        @SuppressWarnings("deprecation")
        static void init(EggAnalytics plugin, Context app) {
            if (!enabled) {
                scheduled.set(false);
                return;
            }
            if (!started.compareAndSet(false, true)) return;
            long t0 = SystemClock.elapsedRealtime();
            try {
                // The provider used to call this on the main thread at process
                // start. It is deprecated because of that provider; with the
                // provider removed, this is the init.
                if (!com.facebook.FacebookSdk.isInitialized()) {
                    com.facebook.FacebookSdk.sdkInitialize(app);
                }
                if (!enabled) {
                    disable();
                    started.set(false);
                    scheduled.set(false);
                    return;
                }
                com.facebook.FacebookSdk.setAdvertiserIDCollectionEnabled(true);
                com.facebook.FacebookSdk.setAutoInitEnabled(true);
                com.facebook.FacebookSdk.fullyInitialize();
                com.facebook.FacebookSdk.setAutoLogAppEventsEnabled(true);
                if (app instanceof Application) {
                    // Install (once per install). Lifecycle callbacks alone miss
                    // it, because the activity has already resumed by now.
                    com.facebook.appevents.AppEventsLogger.activateApp((Application) app);
                }
                MAIN.post(() -> {
                    try {
                        if (enabled) activateCurrent(plugin);
                    } catch (Throwable t) {
                        Log.w(TAG, "Meta activate failed", t);
                    }
                    BG.execute(() -> {
                        if (!enabled) {
                            synchronized (pending) {
                                pending.clear();
                            }
                            disable();
                            ready = false;
                            started.set(false);
                            scheduled.set(false);
                            return;
                        }
                        flush();
                        Log.i(TAG, "Meta SDK ready in " + (SystemClock.elapsedRealtime() - t0)
                                + " ms on " + Thread.currentThread().getName()
                                + " (install and activate requested)");
                    });
                });
            } catch (Throwable t) {
                started.set(false);
                scheduled.set(false);
                synchronized (pending) {
                    pending.clear();
                }
                Log.w(TAG, "Meta SDK init failed", t);
            }
        }

        /** fb_mobile_activate_app for the activity that is already resumed. Main thread. */
        static void activateCurrent(EggAnalytics plugin) {
            Activity activity = plugin.getActivity();
            if (activity == null || activity.isFinishing() || activity.isDestroyed()) return;
            com.facebook.appevents.internal.ActivityLifecycleTracker.onActivityResumed(activity);
        }

        static void enableLogging(Context app) {
            try {
                com.facebook.FacebookSdk.setAdvertiserIDCollectionEnabled(true);
                com.facebook.FacebookSdk.setAutoInitEnabled(true);
                com.facebook.FacebookSdk.fullyInitialize();
                com.facebook.FacebookSdk.setAutoLogAppEventsEnabled(true);
                if (app instanceof Application) {
                    com.facebook.appevents.AppEventsLogger.activateApp((Application) app);
                }
                EggAnalytics plugin = pluginRef.get();
                if (plugin != null) {
                    MAIN.post(() -> {
                        try {
                            if (enabled) activateCurrent(plugin);
                        } catch (Throwable t) {
                            Log.w(TAG, "Meta activate failed", t);
                        }
                    });
                }
            } catch (Throwable t) {
                Log.w(TAG, "Meta re-enable failed", t);
            }
        }

        static void disable() {
            try {
                if (!com.facebook.FacebookSdk.isInitialized()) return;
                com.facebook.FacebookSdk.setAutoLogAppEventsEnabled(false);
                com.facebook.FacebookSdk.setAdvertiserIDCollectionEnabled(false);
                com.facebook.FacebookSdk.setAutoInitEnabled(false);
            } catch (Throwable t) {
                Log.w(TAG, "Meta disable failed", t);
            }
        }

        static void flush() {
            List<Pending> batch;
            synchronized (pending) {
                ready = true;
                batch = new ArrayList<>(pending);
                pending.clear();
            }
            for (Pending event : batch) log(event.context, event.name, event.params);
        }

        static void log(Context c, String name, Bundle b) {
            com.facebook.appevents.AppEventsLogger.newLogger(c).logEvent(name, b);
        }

        static final class Pending {
            final Context context;
            final String name;
            final Bundle params;

            Pending(Context context, String name, Bundle params) {
                this.context = context;
                this.name = name;
                this.params = params;
            }
        }
    }

    @UsedByGodot
    public void setUserProperty(String name, String value) {
        if (analytics == null) return;
        analytics.setUserProperty(name, value);
    }
}
