package lx.taxidriver;

import me.zed_0xff.zombie_buddy.Patch;
import zombie.vehicles.BaseVehicle;

/** Patches de ZombieBuddy. */
public final class Patches {
    private Patches() { }

    /** Si el taxista choca, los pasajeros no se lastiman: ellos no manejan. */
    @Patch(className = "zombie.vehicles.BaseVehicle", methodName = "damagePlayers", strictMatch = true)
    public static class SafePassengers {
        @Patch.OnEnter(skipOn = true)
        public static boolean onEnter(@Patch.This(readOnly = true) BaseVehicle self) {
            return Api.drivenByTaxi(self);
        }
    }
}
