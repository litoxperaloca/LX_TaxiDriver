package lx.taxidriver;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Comisarias, hospitales y demas lugares del mapa, reconocidos por el nombre de sus habitaciones: asi sirve tambien
 * para los mapas agregados por mods. No usa clases del juego.
 */
final class Places {
    record Spot(String kind, double x, double y) { }
    record Found(Spot spot, double tiles) { }

    private static final double MAX_WALK = 120; // mas lejos de una calle que esto, no sirve de destino

    private final List<Spot> spots = new ArrayList<>();
    private final List<RoadNet.Place> doors = new ArrayList<>();

    Places(RoadNet net, List<Spot> all) {
        for (Spot spot : all) {
            RoadNet.Place door = net.nearest(spot.x, spot.y, MAX_WALK);
            if (door == null) continue;
            spots.add(spot);
            doors.add(door);
        }
    }

    int count() { return spots.size(); }

    /** El mas cercano de cada clase, a por lo menos minDist tiles de calle. */
    Iterable<Found> nearest(RoadNet net, RoadNet.Place from, double minDist) {
        double[] tiles = net.distances(from, doors);
        Map<String, Found> best = new HashMap<>();
        for (int i = 0; i < tiles.length; i++) {
            if (tiles[i] < minDist || Double.isInfinite(tiles[i])) continue;
            Found known = best.get(spots.get(i).kind);
            if (known == null || tiles[i] < known.tiles) best.put(spots.get(i).kind, new Found(spots.get(i), tiles[i]));
        }
        return best.values();
    }

    /** Clase de lugar segun el nombre de una habitacion del mapa, o "" si no interesa. */
    static String kindOf(String room) {
        if (room == null) return "";
        String name = room.toLowerCase(java.util.Locale.ROOT);
        if (name.startsWith("police") || name.equals("ww_sherrif") || name.equals("detectiveoffice")) return "police";
        if (name.startsWith("hospital")) return "hospital";
        if (name.equals("medclinic") || name.equals("clinic") || name.equals("medicaloffice")) return "clinic";
        if (name.startsWith("pharmacy")) return "pharmacy";
        if (name.startsWith("gunstore") || name.equals("hunting") || name.equals("hunterstorage")) return "guns";
        if (name.startsWith("army") || name.equals("oldarmy")) return "army";
        if (name.startsWith("gasstor") || name.equals("gas2go") || name.equals("fossoil")) return "gas";
        if (name.startsWith("grocery") || name.startsWith("gigamart") || name.startsWith("zippee")
            || name.startsWith("cornerstore") || name.equals("conveniencestore") || name.startsWith("generalstore")) return "food";
        if (name.equals("firestorage") || name.equals("firegarage")) return "fire";
        if (name.startsWith("toolstor") || name.equals("ww_toolstore")) return "tools";
        if (name.equals("mechanic") || name.startsWith("carsupply")) return "mechanic";
        if (name.equals("library") || name.equals("universitylibrary") || name.startsWith("bookstor")) return "books";
        return "";
    }
}
