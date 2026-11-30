public enum BandBattery {
    public static func visible(_ snapshot: Snapshot) -> Int? {
        guard snapshot.status.device.status == "ok", !snapshot.freshness.bandSyncStale else { return nil }
        return snapshot.status.device.batteryLevel
    }
}
