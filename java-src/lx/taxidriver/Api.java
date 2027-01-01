package lx.taxidriver;

import java.io.FileInputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;
import se.krka.kahlua.integration.annotations.LuaMethod;
import se.krka.kahlua.vm.KahluaTable;
import zombie.Lua.LuaManager;
import zombie.ZomboidFileSystem;
import zombie.characters.IsoZombie;
import zombie.iso.BuildingDef;
import zombie.iso.IsoWorld;
import zombie.iso.LosUtil;
import zombie.iso.RoomDef;
import zombie.vehicles.BaseVehicle;

/** Lo que usa LXTD_Trips.lua. Los numeros de taxi son de esta partida y no se guardan. */
public final class Api {
    private Api() { }

    private static final Random RANDOM = new Random();
    private static volatile RoadNet net;
    private static volatile Places places;
    private static volatile String problem;
    private static Thread loader;
    private static final Map<Integer, Taxi> taxis = new HashMap<>();
    private static int lastId;

    /** Lee las calles de los mapas de la partida en segundo plano. Hay que llamarlo en cada partida. */
    @LuaMethod(name = "lxtd_load", global = true)
    public static void load() {
        net = null;
        places = null;
        problem = null;
        taxis.clear();
        List<String> files = new ArrayList<>();
        for (String dir : LuaManager.GlobalObject.getLotDirectories()) {
            String file = "media/maps/" + dir + "/streets.xml";
            if (LuaManager.GlobalObject.fileExists(file)) files.add(ZomboidFileSystem.instance.getString(file));
        }
        List<Places.Spot> spots = spots();
        loader = new Thread(() -> read(files, spots), "LX_TaxiDriver calles");
        loader.setDaemon(true);
        loader.start();
    }

    /** Edificios con alguna habitacion que interese: una entrada por edificio y por clase de lugar. */
    private static List<Places.Spot> spots() {
        List<Places.Spot> spots = new ArrayList<>();
        Map<String, String> kinds = new HashMap<>();
        for (BuildingDef building : IsoWorld.instance.metaGrid.getBuildings()) {
            List<String> seen = null;
            for (RoomDef room : building.getRooms()) {
                String kind = kinds.computeIfAbsent(room.getName(), Places::kindOf);
                if (kind.isEmpty() || seen != null && seen.contains(kind)) continue;
                if (seen == null) seen = new ArrayList<>(2);
                seen.add(kind);
                spots.add(new Places.Spot(kind, (room.getX() + room.getX2()) / 2.0, (room.getY() + room.getY2()) / 2.0));
            }
        }
        return spots;
    }

    private static void read(List<String> files, List<Places.Spot> spots) {
        RoadNet roads = new RoadNet();
        String failed = null;
        for (String file : files) {
            try (InputStream in = new FileInputStream(file)) {
                roads.read(in);
            } catch (Exception ex) {
                failed = file + ": " + ex;
                System.out.println("[LX_TaxiDriver] no se pudo leer " + failed);
            }
        }
        try {
            if (roads.streetCount() > 0) roads.build();
        } catch (RuntimeException ex) {
            failed = "red de calles: " + ex;
            ex.printStackTrace();
        }
        if (Thread.currentThread() != loader) return; // ya empezo otra partida
        if (roads.edgeCount() > 0) {
            net = roads;
            places = new Places(roads, spots);
        }
        else problem = failed != null ? failed : "el mapa no trae calles";
    }

    /** "ok", "loading" o el motivo por el que no hay calles. */
    @LuaMethod(name = "lxtd_status", global = true)
    public static String status() { return net != null ? "ok" : problem != null ? problem : "loading"; }

    /** Punto de calle mas cercano: tabla {x, y, dist, street}, o nil si no hay a menos de maxDist. */
    @LuaMethod(name = "lxtd_road", global = true)
    public static KahluaTable road(double x, double y, double maxDist) {
        RoadNet.Place place = net == null ? null : net.nearest(x, y, maxDist);
        if (place == null) return null;
        KahluaTable out = LuaManager.platform.newTable();
        out.rawset("x", place.x());
        out.rawset("y", place.y());
        out.rawset("dist", place.dist());
        out.rawset("street", place.street());
        return out;
    }

    /** Distancia por calle desde (x, y) a cada {x, y} de la lista. -1 donde no se llega. */
    @LuaMethod(name = "lxtd_distances", global = true)
    public static KahluaTable distances(double x, double y, KahluaTable points) {
        KahluaTable out = LuaManager.platform.newTable();
        RoadNet.Place from = net == null ? null : net.nearest(x, y, 400);
        if (from == null) return out;
        List<RoadNet.Place> targets = new ArrayList<>();
        for (int i = 1; i <= points.len(); i++) {
            KahluaTable point = (KahluaTable) points.rawget(i);
            targets.add(net.nearest(number(point, "x"), number(point, "y"), 400));
        }
        double[] found = net.distances(from, targets);
        for (int i = 0; i < found.length; i++) out.rawset(i + 1, (Object) (Double.isInfinite(found[i]) ? -1.0 : found[i]));
        return out;
    }

    /**
     * El lugar de cada clase mas cercano por calle a (x, y): tabla clase -> {x, y, tiles}. Saltea los que estan a
     * menos de minDist, que es donde ya esta el taxi.
     */
    @LuaMethod(name = "lxtd_places", global = true)
    public static KahluaTable places(double x, double y, double minDist) {
        KahluaTable out = LuaManager.platform.newTable();
        RoadNet roads = net;
        Places known = places;
        RoadNet.Place from = roads == null || known == null ? null : roads.nearest(x, y, 400);
        if (from == null) return out;
        for (Places.Found found : known.nearest(roads, from, minDist)) {
            KahluaTable entry = LuaManager.platform.newTable();
            entry.rawset("x", found.spot().x());
            entry.rawset("y", found.spot().y());
            entry.rawset("tiles", found.tiles());
            out.rawset(found.spot().kind(), entry);
        }
        return out;
    }

    private static double number(KahluaTable table, String key) { return ((Number) table.rawget(key)).doubleValue(); }

    /** Pide un taxi para la calle mas cercana a (x, y); sale de un punto al azar entre min y max tiles. nil si no se puede. */
    @LuaMethod(name = "lxtd_order", global = true)
    public static Double order(double x, double y, double min, double max) {
        RoadNet.Place target = net == null ? null : net.nearest(x, y, 400);
        if (target == null) return null;
        RoadNet.Place from = net.randomAround(target, min, max, Math.min(100, min * 0.5), RANDOM);
        if (from == null) return null;
        List<double[]> path = net.route(from, target, 0, 0, 0);
        if (path == null) return null;
        Taxi taxi = add();
        taxi.target = target;
        taxi.setPath(path);
        return (double) taxi.id;
    }

    private static Taxi add() {
        Taxi taxi = new Taxi(++lastId);
        taxis.put(taxi.id, taxi);
        return taxi;
    }

    /** Taxis que quedaron guardados con la partida y nadie maneja (los marca LXTD_Trips.lua en su modData). */
    @LuaMethod(name = "lxtd_strays", global = true)
    public static KahluaTable strays() {
        KahluaTable out = LuaManager.platform.newTable();
        int n = 0;
        for (BaseVehicle vehicle : IsoWorld.instance.currentCell.getVehicles()) {
            if (!vehicle.hasModData() || vehicle.getModData().rawget("LXTD") == null || drivenByTaxi(vehicle)) continue;
            out.rawset(++n, (Object) vehicle);
        }
        return out;
    }

    /** Lo usa el parche de choques, ademas de este archivo. */
    public static boolean drivenByTaxi(BaseVehicle vehicle) {
        for (Taxi taxi : taxis.values()) if (taxi.vehicle == vehicle) return true;
        return false;
    }

    /** Vuelve a manejar un taxi guardado con la partida. */
    @LuaMethod(name = "lxtd_adopt", global = true)
    public static Double adopt(BaseVehicle vehicle) {
        for (Taxi taxi : taxis.values()) if (taxi.vehicle == vehicle) return (double) taxi.id;
        Taxi taxi = add();
        taxi.adopt(vehicle);
        return (double) taxi.id;
    }

    /** Ruta nueva desde donde esta el taxi. Devuelve el largo en tiles, o nil si no hay camino. */
    @LuaMethod(name = "lxtd_go", global = true)
    public static Double go(double id, double x, double y) {
        Taxi taxi = taxi(id);
        if (taxi == null || net == null) return null;
        RoadNet.Place from = net.nearest(taxi.x(), taxi.y(), 400), target = net.nearest(x, y, 400);
        if (from == null || target == null) return null;
        double heading = taxi.vehicle != null ? taxi.heading()
            : Math.atan2(taxi.track.dirX[taxi.station()], taxi.track.dirY[taxi.station()]);
        List<double[]> path = net.route(from, target, Math.sin(heading), Math.cos(heading), 60);
        if (path == null) return null;
        taxi.target = target;
        taxi.setPath(path);
        return taxi.left();
    }

    /** Cambia el destino sin frenar. false si hay que parar y pegar la vuelta: ahi va lxtd_go con el auto quieto. */
    @LuaMethod(name = "lxtd_retarget", global = true)
    public static boolean retarget(double id, double x, double y) {
        Taxi taxi = taxi(id);
        RoadNet.Place target = taxi == null || net == null ? null : net.nearest(x, y, 400);
        return target != null && taxi.retarget(net, target);
    }

    /** Ruta para irse: a cualquier lado, a unos dist tiles. */
    @LuaMethod(name = "lxtd_goAway", global = true)
    public static boolean goAway(double id, double dist) {
        Taxi taxi = taxi(id);
        if (taxi == null || net == null) return false;
        RoadNet.Place from = net.nearest(taxi.x(), taxi.y(), 400);
        RoadNet.Place to = from == null ? null : net.randomAround(from, dist, dist * 1.5, dist * 0.4, RANDOM);
        return to != null && go(id, to.x(), to.y()) != null;
    }

    /** Mueve por su ruta un taxi que todavia no esta en el mundo (negativo: para atras). Devuelve lo que le falta. */
    @LuaMethod(name = "lxtd_advance", global = true)
    public static double advance(double id, double tiles) {
        Taxi taxi = taxi(id);
        if (taxi == null || taxi.vehicle != null || taxi.track == null) return 0;
        taxi.at = Math.max(0, Math.min(taxi.track.length(), taxi.at + tiles));
        return taxi.left();
    }

    /** Lo pone en el mundo si su lugar de la ruta esta cargado. Devuelve el vehiculo, o nil. */
    @LuaMethod(name = "lxtd_appear", global = true)
    public static BaseVehicle appear(double id, String script, double skin) {
        Taxi taxi = taxi(id);
        return taxi != null && taxi.track != null && taxi.appear(script, (int) skin) ? taxi.vehicle : null;
    }

    /** Un cuadro de manejo, velocidad en km/h: "drive", "arrived", "blocked" o "gone". */
    @LuaMethod(name = "lxtd_drive", global = true)
    public static String drive(double id, double kmh) {
        Taxi taxi = taxi(id);
        return taxi == null || taxi.track == null ? "gone" : taxi.drive(kmh / 3.6);
    }

    /** Un cuadro quieto con el freno puesto. false si el vehiculo ya no esta. */
    @LuaMethod(name = "lxtd_park", global = true)
    public static boolean park(double id) {
        Taxi taxi = taxi(id);
        if (taxi == null || taxi.gone()) return false;
        taxi.park();
        return true;
    }

    /** Un asiento para el artillero o los mercenarios mientras van adentro: nadie mas se puede sentar ahi. */
    @LuaMethod(name = "lxtd_seat", global = true)
    public static void seat(double id, double seat, boolean taken) {
        Taxi taxi = taxi(id);
        if (taxi != null) taxi.crewSeat((int) seat, taken);
    }

    @LuaMethod(name = "lxtd_hop", global = true)
    public static boolean hop(double id) {
        Taxi taxi = taxi(id);
        return taxi != null && taxi.hop();
    }

    /** Hay algo adelante que no se corre. */
    @LuaMethod(name = "lxtd_wantsHorn", global = true)
    public static boolean wantsHorn(double id) {
        Taxi taxi = taxi(id);
        return taxi != null && taxi.vehicle != null && taxi.pilot.honk;
    }

    /** Hay mapa cargado alrededor del taxi como para que siga siendo un vehiculo. */
    @LuaMethod(name = "lxtd_hasRoom", global = true)
    public static boolean hasRoom(double id) {
        Taxi taxi = taxi(id);
        return taxi != null && Taxi.roomAround(taxi.x(), taxi.y());
    }

    /** El zombi a la vista mas cercano al taxi, o nil. La gente de Bandits usa cuerpos de zombi y no cuenta. */
    @LuaMethod(name = "lxtd_prey", global = true)
    public static IsoZombie prey(double id, double radius) {
        Taxi taxi = taxi(id);
        if (taxi == null || taxi.vehicle == null) return null;
        IsoZombie best = null;
        double x = taxi.x(), y = taxi.y(), bestD = radius * radius;
        List<IsoZombie> zombies = IsoWorld.instance.currentCell.getZombieList();
        for (int i = 0; i < zombies.size(); i++) {
            IsoZombie zombie = zombies.get(i);
            double dx = zombie.getX() - x, dy = zombie.getY() - y, d = dx * dx + dy * dy;
            if (d >= bestD || Math.abs(zombie.getZ()) > 0.5F || zombie.isDead() || zombie.getCurrentSquare() == null
                    || zombie.getVariableBoolean("Bandit") || zombie.isReanimatedForGrappleOnly()) continue;
            LosUtil.TestResults sight = LosUtil.lineClear(IsoWorld.instance.currentCell, (int) Math.floor(x), (int) Math.floor(y), 0,
                (int) Math.floor(zombie.getX()), (int) Math.floor(zombie.getY()), 0, false);
            if (sight == LosUtil.TestResults.Blocked || sight == LosUtil.TestResults.ClearThroughClosedDoor) continue;
            bestD = d;
            best = zombie;
        }
        return best;
    }

    @LuaMethod(name = "lxtd_left", global = true)
    public static double left(double id) {
        Taxi taxi = taxi(id);
        return taxi == null || taxi.track == null ? 0 : Math.max(0, taxi.left());
    }

    /** Donde esta: tabla {x, y, tx, ty, street}; tx, ty y street son del destino. */
    @LuaMethod(name = "lxtd_where", global = true)
    public static KahluaTable where(double id) {
        Taxi taxi = taxi(id);
        if (taxi == null || taxi.vehicle == null && taxi.track == null) return null;
        KahluaTable out = LuaManager.platform.newTable();
        out.rawset("x", taxi.x());
        out.rawset("y", taxi.y());
        if (taxi.target != null) {
            out.rawset("tx", taxi.target.x());
            out.rawset("ty", taxi.target.y());
            out.rawset("street", taxi.target.street());
        }
        return out;
    }

    /** Saca el vehiculo del mundo; el taxi sigue su ruta como punto. */
    @LuaMethod(name = "lxtd_vanish", global = true)
    public static void vanish(double id) {
        Taxi taxi = taxi(id);
        if (taxi != null) taxi.vanish();
    }

    /** Termina con el taxi. Con keepCar el vehiculo queda donde esta, sin conductor. */
    @LuaMethod(name = "lxtd_finish", global = true)
    public static void finish(double id, boolean keepCar) {
        Taxi taxi = taxis.remove((int) id);
        if (taxi == null) return;
        if (keepCar) taxi.leaveVehicle(); else taxi.vanish();
    }

    private static Taxi taxi(double id) { return taxis.get((int) id); }
}
