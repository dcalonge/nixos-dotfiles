pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Singleton {
    id: root

    property var entries: []
    property int nextUid: 1
    readonly property int unreadCount: entries.filter(e => e.unread).length

    function extractOtp(summary, body) {
        const text = (summary || "") + " " + (body || "");
        if (!/\b(code|otp|pin|passcode|verification|verify|2fa|login|sign[- ]in|security|token)\b/i.test(text))
            return "";
        const m = text.match(/(?:^|[\s:(\["'-])(\d{4,8})(?=[\s.,;:)\]"'-]|$)/);
        return m ? m[1] : "";
    }

    function iconFor(item) {
        if (!item)
            return "";
        const direct = Theme.iconPath(item.appIcon);
        if (direct)
            return direct;
        const entry = (item.desktopEntry && (DesktopEntries.byId(item.desktopEntry) || DesktopEntries.heuristicLookup(item.desktopEntry)))
            || (item.appName && (DesktopEntries.byId(item.appName) || DesktopEntries.heuristicLookup(item.appName)));
        const resolved = entry?.icon ? Theme.iconPath(entry.icon) : "";
        if (resolved)
            return resolved;
        return item.appName ? Theme.iconPath(item.appName.toLowerCase()) : "";
    }

    function record(n, markRead) {
        if (!n)
            return;
        const item = {
            uid: nextUid++,
            appName: n.appName || "",
            desktopEntry: n.desktopEntry || "",
            summary: n.summary || n.appName || "Notification",
            body: n.body || "",
            appIcon: n.appIcon || "",
            image: n.image && !String(n.image).startsWith("image://") ? String(n.image) : "",
            critical: n.urgency === NotificationUrgency.Critical,
            otpCode: extractOtp(n.summary, n.body),
            timestamp: Date.now(),
            unread: !markRead
        };
        entries = [item].concat(entries).slice(0, 100);
        save();
    }

    function markAllRead() {
        if (unreadCount === 0)
            return;
        entries = entries.map(e => e.unread ? Object.assign({}, e, {
                unread: false
            }) : e);
        save();
    }

    function remove(uid) {
        entries = entries.filter(e => e.uid !== uid);
        save();
    }

    function clear() {
        if (entries.length === 0)
            return;
        entries = [];
        save();
    }

    function relativeTime(ts) {
        if (!ts)
            return "";
        const diff = Math.max(0, Math.floor((Date.now() - ts) / 1000));
        if (diff < 60)
            return "Just now";
        if (diff < 3600)
            return Math.floor(diff / 60) + "m ago";
        const d = new Date(ts);
        const now = new Date();
        if (d.toDateString() === now.toDateString())
            return Qt.formatTime(d, "HH:mm");
        const yest = new Date(now.getTime() - 86400000);
        if (d.toDateString() === yest.toDateString())
            return "Yesterday";
        return Qt.formatDate(d, "MMM d");
    }

    function save() {
        store.setText(JSON.stringify(entries));
    }

    FileView {
        id: store
        path: Quickshell.statePath("notifications-history.json")
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (Array.isArray(parsed)) {
                    root.entries = parsed.slice(0, 100);
                    let maxUid = 0;
                    for (const e of root.entries) {
                        if (e.uid > maxUid)
                            maxUid = e.uid;
                    }
                    root.nextUid = maxUid + 1;
                }
            } catch (e) {
                root.entries = [];
            }
        }
    }
}
