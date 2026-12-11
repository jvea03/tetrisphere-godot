#ifndef EGGANALYTICS_H
#define EGGANALYTICS_H

// Firebase Analytics on iOS, as the same "EggAnalytics" singleton the Android
// plugin gives scripts/meta/analytics.gd: start(), logEvent(), setUserProperty().
// Firebase itself comes in as a Swift package (addons/EggAnalytics/export_plugin.gd)
// and is called through the Objective-C runtime, so this builds against Godot's
// headers alone. setMeta() does the same for the Meta SDK (FacebookCore, also a
// Swift package): it starts only while analytics are allowed (consent, Settings).
// requestReview() shows the App Store rating sheet (SKStoreReviewController).
// The notify* methods are the local reminders (scripts/meta/notify.gd), the same
// four calls as the Android EggNotify plugin, through UNUserNotificationCenter.
// Not compiled or run on Windows: first built on the Mac by tools/ios-setup.sh.

#include "core/object/class_db.h"
#include "core/object/object.h"
#include "core/variant/dictionary.h"

class EggAnalytics : public Object {
	GDCLASS(EggAnalytics, Object);

	bool started = false;
	bool meta_started = false;

protected:
	static void _bind_methods();

public:
	void start(String api_key, String app_id, String project_id, String sender_id);
	void logEvent(String name, Dictionary params);
	void setUserProperty(String name, String value);
	void setMeta(bool on);
	void logMetaEvent(String name, Dictionary params);
	bool attAuthorized();

	void notifyCancelAll();
	void notifySchedule(int id, String title, String body, int seconds);
	bool notifyHasPermission();
	void notifyRequestPermission();
	void requestReview();

	EggAnalytics();
	~EggAnalytics();
};

#endif
