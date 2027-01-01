package lx.taxidriver;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.joml.Quaternionf;
import org.joml.Vector3f;
import zombie.GameTime;
import zombie.characters.IsoPlayer;
import zombie.core.physics.Bullet;
import zombie.core.physics.CarController;
import zombie.core.physics.Transform;
import zombie.core.physics.WorldSimulation;
import zombie.iso.IsoCell;
import zombie.iso.IsoChunk;
import zombie.iso.IsoDirections;
import zombie.iso.IsoGridSquare;
import zombie.iso.IsoWorld;
import zombie.vehicles.BaseVehicle;
import zombie.vehicles.VehiclePart;
import zombie.vehicles.VehiclesDB2;

/**
 * Un taxi. Mientras esta lejos de los jugadores es solo un punto que avanza por su ruta; al llegar a la zona
 * cargada pasa a ser un vehiculo del juego, manejado con el mismo motor de fisica que usa un jugador.
 *
 * El conductor es un IsoPlayer que no se agrega al mundo: ocupa el asiento 0 para que el juego trate al auto
 * como manejado (sin conductor lo frena en cada cuadro) y para que nadie se siente ahi.
 */
final class Taxi {
    final int id;
    RoadNet.Place target;
    Track track;
    private List<double[]> path; // la ruta tal como salio de la red de calles
    double at;                 // estacion, mientras es virtual
    BaseVehicle vehicle;
    private IsoPlayer driver;
    private final Map<Integer, IsoPlayer> crew = new HashMap<>(); // la gente del taxi que va adentro, por asiento
    private final World world = new World();
    final Pilot pilot = new Pilot(new Obstacles(world));
    private double sinceRepair;
    private double starting;

    private final Vector3f forward = new Vector3f(), velocity = new Vector3f();

    Taxi(int id) { this.id = id; }

    double left() { return vehicle == null ? track.length() - at : pilot.remaining(); }

    int station() { return vehicle == null ? (int) Math.min(track.size - 1, Math.max(0, at)) : pilot.station; }

    double x() { return vehicle == null ? track.x[station()] : vehicle.getX(); }

    double y() { return vehicle == null ? track.y[station()] : vehicle.getY(); }

    void setPath(List<double[]> path) {
        this.path = path;
        track = Track.from(path);
        at = 0;
        if (vehicle != null) pilot.follow(track, vehicle.getX(), vehicle.getY());
    }

    /**
     * Ruta nueva sin frenar: sigue por la de ahora lo que tarda en poder doblar y recien ahi se desvia. false si
     * desde ese punto la ruta nueva sale para atras, o si esta maniobrando.
     */
    boolean retarget(RoadNet net, RoadNet.Place target) {
        if (vehicle == null || track == null || pilot.manoeuvring()) return false;
        List<double[]> next = Track.divert(path, track, pilot.station, Math.abs(vehicle.getCurrentSpeedKmHour()) / 3.6, net, target);
        if (next == null) return false;
        this.target = target;
        setPath(next);
        return true;
    }

    // ---------------------------------------------------------------- aparecer y desaparecer

    /** Pasa a ser un vehiculo si su lugar de la ruta ya esta cargado. */
    boolean appear(String script, int skin) {
        if (vehicle != null) return true;
        int from = station();
        for (int s = from; s < Math.min(track.size, from + 40); s++) {
            if (!roomAround(track.x[s], track.y[s])) return false;
            pilot.world.refresh();
            pilot.track = track;
            for (int k = 0; k < 9; k++) {
                double lane = (k + 1) / 2 * (k % 2 == 0 ? 0.5 : -0.5);
                double x = track.x[s] - track.dirY[s] * lane, y = track.y[s] + track.dirX[s] * lane;
                if (!pilot.poseFree(x, y, track.dirX[s], track.dirY[s], 0.2)) continue;
                if (!create(script, skin, x, y, Math.atan2(track.dirX[s], track.dirY[s]))) continue;
                board();
                pilot.follow(track, x, y);
                pilot.station = s;
                return true;
            }
        }
        return false;
    }

    /** Hay al menos dos chunks cargados para cada lado: con menos, el juego frena al auto solo. */
    static boolean roomAround(double x, double y) {
        IsoCell cell = IsoWorld.instance.currentCell;
        for (int dx = -1; dx <= 1; dx++) {
            for (int dy = -1; dy <= 1; dy++) {
                if (cell.getGridSquare((int) Math.floor(x) + dx * 17, (int) Math.floor(y) + dy * 17, 0) == null) return false;
            }
        }
        return true;
    }

    private boolean create(String script, int skin, double x, double y, double heading) {
        IsoGridSquare square = IsoWorld.instance.currentCell.getGridSquare((int) Math.floor(x), (int) Math.floor(y), 0);
        if (square == null || square.chunk == null) return false;
        BaseVehicle v = new BaseVehicle(IsoWorld.instance.currentCell);
        v.setScriptName(script);
        v.setScript();
        if (v.getScript() == null) return false;
        v.setSkinIndex(Math.max(0, Math.min(skin, v.getSkinCount() - 1)));
        v.setDir(IsoDirections.N);
        v.savedRot.setAngleAxis((float) heading, 0, 1, 0);
        v.jniTransform.setRotation(v.savedRot);
        v.setX((float) x);
        v.setY((float) y);
        v.setZ(0);
        if (!IsoChunk.doSpawnedVehiclesInInvalidPosition(v)) return false;
        v.setPreviouslyMoved(true); // sin esto el juego deja una llave tirada cerca
        v.setSquare(square);
        square.chunk.vehicles.add(v);
        v.chunk = square.chunk;
        v.addToWorld();
        VehiclesDB2.instance.addVehicle(v);
        vehicle = v;
        world.self = v;
        v.repair();
        v.setAlarmed(false);
        emptyTrunk();
        unlock();
        return true;
    }

    /** Toma un taxi que ya estaba en la partida (se guardo a mitad de viaje). */
    void adopt(BaseVehicle v) {
        vehicle = v;
        world.self = v;
        board();
    }

    /** Sube al conductor. */
    private void board() {
        if (driver == null) driver = person();
        sit(0, driver);
    }

    private static IsoPlayer person() {
        IsoPlayer person = new IsoPlayer(IsoWorld.instance.currentCell);
        person.setInvulnerable(true);
        person.setGodMod(true);
        return person;
    }

    private void sit(int seat, IsoPlayer person) {
        vehicle.setPassenger(seat, person, new Vector3f());
        person.setVehicle(vehicle);
        person.setX(vehicle.getX());
        person.setY(vehicle.getY());
    }

    private void stand(int seat, IsoPlayer person) {
        if (person == null) return;
        if (vehicle.getCharacter(seat) == person) vehicle.clearPassenger(seat);
        person.setVehicle(null);
    }

    /** Ocupa o libera un asiento para la gente del taxi, que no se ve. Si ya hay un jugador sentado, se lo deja. */
    void crewSeat(int seat, boolean taken) {
        if (vehicle == null || vehicle.isRemovedFromWorld() || seat <= 0 || seat >= vehicle.getMaxPassengers()) return;
        if (!taken) stand(seat, crew.remove(seat));
        else if (!vehicle.isSeatOccupied(seat)) sit(seat, crew.computeIfAbsent(seat, key -> person()));
    }

    /** Deja el auto sin conductor, como cualquier otro. */
    void leaveVehicle() {
        if (vehicle == null) return;
        stand(0, driver);
        crew.forEach(this::stand);
        crew.clear();
        if (vehicle.getController() != null) vehicle.getController().getClientControls().reset();
        vehicle = null;
        world.self = null;
    }

    /** Saca el auto del mundo. */
    void vanish() {
        BaseVehicle v = vehicle;
        if (v == null) return;
        double x = v.getX(), y = v.getY();
        leaveVehicle();
        if (!v.isRemovedFromWorld()) v.permanentlyRemove();
        if (track != null) at = track.nearest(x, y, pilot.station, 10, 20);
    }

    boolean gone() { return vehicle == null || vehicle.isRemovedFromWorld() || vehicle.getController() == null; }

    private void emptyTrunk() {
        for (int i = 0; i < vehicle.getPartCount(); i++) {
            VehiclePart part = vehicle.getPartByIndex(i);
            if (part.getItemContainer() == null) continue;
            part.getItemContainer().clear();
            part.getItemContainer().setExplored(true); // que el juego no le ponga botin
        }
    }

    /** Roces y zombis: el taxi no se rompe en el camino. La nafta si se gasta. */
    private void repair() {
        VehiclePart tank = vehicle.getPartById("GasTank");
        float gas = tank == null ? 0 : tank.getContainerContentAmount();
        vehicle.repair();
        if (tank != null) tank.setContainerContentAmount(gas);
    }

    void unlock() {
        for (int seat = 0; seat < vehicle.getMaxPassengers(); seat++) {
            VehiclePart door = vehicle.getPassengerDoor(seat);
            if (door != null && door.getDoor() != null) door.getDoor().setLocked(false);
        }
    }

    // ---------------------------------------------------------------- manejar

    /** Un cuadro de manejo. Devuelve "drive", "arrived", "blocked" o "gone". */
    String drive(double cruise) {
        if (gone()) return "gone";
        double dt = Math.min(0.1, GameTime.getInstance().getRealworldSecondsSinceLastUpdate());
        if (dt <= 0) return "drive";
        if (vehicle.getCharacter(0) != driver) board();
        if (!vehicle.isEngineRunning()) {
            if (starting == 0) vehicle.engineDoStartingSuccess();
            starting += dt;
            if (starting > 2.5) vehicle.engineDoRunning();
            park();
            return "drive";
        }
        starting = 0;
        sinceRepair += dt;
        if (sinceRepair > 5) {
            sinceRepair = 0;
            repair();
            if (upsideDown()) place(vehicle.getX(), vehicle.getY(), heading());
        }
        vehicle.getForwardVector(forward);
        double length = Math.max(1e-6, Math.hypot(forward.x, forward.z)), fx = forward.x / length, fy = forward.z / length;
        vehicle.getLinearVelocity(velocity);
        double speed = velocity.x * fx + velocity.z * fy;
        Pilot.State state = pilot.update(vehicle.getX(), vehicle.getY(), fx, fy, speed, dt, cruise);
        if (state == Pilot.State.ARRIVED) {
            park();
            return "arrived";
        }
        steer(speed);
        return state == Pilot.State.BLOCKED ? "blocked" : "drive";
    }

    /**
     * Pasa la orden del piloto al auto. El juego solo entiende teclas (acelerar, frenar, doblar a fondo), asi que
     * primero corre su control normal, que maneja marchas, sonido y luces, y despues se le repite la orden al
     * motor de fisica con la fuerza y el angulo justos.
     */
    private void steer(double speed) {
        CarController car = vehicle.getController();
        CarController.ClientControls keys = car.getClientControls();
        double along = speed * pilot.gear, error = pilot.targetSpeed - along;
        boolean stop = pilot.targetSpeed < 0.05;
        boolean brake = stop || error < -0.6;
        boolean gas = !brake && error > 0.1;
        keys.reset();
        boolean ahead = pilot.gear > 0;
        if (brake) {
            if (Math.abs(speed) < 0.6) keys.brake = true;
            else if (speed > 0) keys.backward = true;
            else keys.forward = true;
        } else if (gas) {
            if (ahead) keys.forward = true; else keys.backward = true;
        }
        vehicle.updatePhysics();
        float wheel = (float) -pilot.steer, engine = 0, braking = 0;
        if (brake) braking = (float) (vehicle.getBrakingForce() * Pilot.clamp(0.25 + Math.abs(error) * 0.35, 0.3, 4));
        else if (gas) engine = (float) (car.engineForce * Pilot.clamp(0.3 + error * 0.4, 0.3, 1));
        else braking = car.brakingForce;
        if (car.isBreak() && !brake) { engine = 0; braking = car.brakingForce; } // borde de lo cargado: manda el juego
        vehicle.setCurrentSteering(wheel);
        Bullet.controlVehicle(vehicle.getId(), engine, braking, wheel);
    }

    /** Quieto, con el freno puesto. */
    void park() {
        if (gone()) return;
        if (vehicle.getCharacter(0) != driver) board();
        if (vehicle.getCurrentAbsoluteSpeedKmHour() < 1) {
            vehicle.getController().park(); // frenar "con el pedal" pone el juego en velocidad normal en cada cuadro
            return;
        }
        CarController.ClientControls keys = vehicle.getController().getClientControls();
        keys.reset();
        keys.brake = true;
        vehicle.updatePhysics();
    }

    double heading() {
        vehicle.getForwardVector(forward);
        return Math.atan2(forward.x, forward.z);
    }

    private boolean upsideDown() { return vehicle.getUpVectorDot() < 0.5F; }

    /** Pasa del otro lado de lo que corta el camino. */
    boolean hop() {
        if (gone()) return false;
        double[] to = pilot.beyond(6, 45);
        if (to == null) return false;
        int s = (int) to[0];
        place(to[1], to[2], Math.atan2(track.dirX[s], track.dirY[s]));
        pilot.jumped(s);
        return true;
    }

    private void place(double x, double y, double heading) {
        Transform transform = new Transform();
        vehicle.getWorldTransform(transform);
        transform.setRotation(new Quaternionf().setAngleAxis((float) heading, 0F, 1F, 0F));
        transform.origin.x = (float) x - WorldSimulation.instance.offsetX;
        transform.origin.z = (float) y - WorldSimulation.instance.offsetY;
        vehicle.setWorldTransform(transform);
    }
}
