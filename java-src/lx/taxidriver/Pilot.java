package lx.taxidriver;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.PriorityQueue;

/**
 * El que maneja: a partir de donde esta el auto decide volante, marcha y velocidad.
 * No usa clases del juego: se prueba fuera de el con un auto simulado sobre el mapa real.
 *
 * Dos formas de manejar:
 *  - ruta: sigue el trazado y se corre de carril para esquivar lo que haya adelante;
 *  - maniobra: a paso de hombre y con marcha atras, para dar la vuelta o salir de un lugar trabado.
 */
final class Pilot {
    enum State { DRIVING, ARRIVED, BLOCKED }

    // Medidas del taxi, en tiles.
    static final double HALF_WIDTH = 0.85, HALF_LENGTH = 2.4, WHEELBASE = 2.66;
    private static final double REAR = WHEELBASE / 2;

    private static final double HARD = 1.1;      // mas cerca que esto no se planea pasar
    private static final double SOFT = 2.0;      // desde aca se aleja si puede
    private static final double LANE_STEP = 0.5;
    private static final int LANES = 14;         // carriles de medio tile a cada lado
    private static final double BRAKE = 3.0;     // frenada con la que se planea, tiles/s2
    private static final double SIDE = 3.0;      // aceleracion lateral en curva
    static final double MAX_STEER = 0.75;

    private static final double PLAN_EVERY = 0.15;

    final Obstacles world;
    Track track;
    int station;

    // Orden para el auto.
    double steer;        // radianes, positivo a la derecha
    int gear = 1;        // 1 adelante, -1 marcha atras
    double targetSpeed;  // tiles/s, siempre positivo
    boolean honk;        // hay algo adelante que no se corre

    private double sincePlan = 1e9;
    private double[] planX = new double[0], planY = new double[0];
    private double planSpeed;
    private int stopStation;      // donde se corta el paso, o -1
    private double blockedFor, stuckFor;
    private int tries;
    private int triesStation = -1000;

    private List<double[]> manoeuvre; // {x, y del eje trasero, rumbo, marcha}
    private int step;
    private double stepFor;
    private final List<Bump> bumps = new ArrayList<>();
    private double clock;

    /** Lugar donde el auto se trabo contra algo que no se ve en el mapa. */
    private record Bump(Obstacles.Box box, double until) { }

    Pilot(Obstacles world) { this.world = world; }

    void follow(Track track, double x, double y) {
        this.track = track;
        station = track.nearest(x, y, 0, 0, Math.min(40, track.size));
        manoeuvre = null;
        sincePlan = 1e9;
        blockedFor = stuckFor = 0;
        tries = 0;
        triesStation = -1000;
        honk = false;
    }

    double remaining() { return track == null ? 0 : track.size - 1 - station; }

    boolean manoeuvring() { return manoeuvre != null; }

    /** speed: tiles/s, negativa marcha atras. dirX, dirY: hacia donde apunta el auto. */
    State update(double x, double y, double dirX, double dirY, double speed, double dt, double cruise) {
        clock += dt;
        bumps.removeIf(b -> b.until < clock);
        station = track.nearest(x, y, station, 3, 12);
        if (remaining() < 1.5 && Math.abs(speed) < 0.6 && manoeuvre == null) {
            targetSpeed = 0;
            return State.ARRIVED;
        }
        watchStuck(x, y, dirX, dirY, speed, dt);
        if (manoeuvre != null) return drivePlan(x, y, dirX, dirY, speed, dt);

        double heading = angle(dirX, dirY), error = wrap(angle(track.dirX[station], track.dirY[station]) - heading);
        double off = Math.hypot(track.x[station] - x, track.y[station] - y);
        if (Math.abs(error) > Math.toRadians(65) || off > 8) {
            targetSpeed = 0;
            steer = 0;
            if (Math.abs(speed) < 0.8) return startManoeuvre(x, y, heading, station + 3);
            return State.DRIVING;
        }
        sincePlan += dt;
        if (sincePlan >= PLAN_EVERY) {
            sincePlan = 0;
            plan(x, y, dirX, dirY, Math.max(0, speed), cruise);
        }
        gear = 1;
        targetSpeed = planSpeed;
        pursue(x - dirX * REAR, y - dirY * REAR, dirX, dirY, speed);

        boolean held = stopStation >= 0 && targetSpeed < 0.5 && Math.abs(speed) < 0.6;
        blockedFor = held ? blockedFor + dt : 0;
        honk = blockedFor > 1.0;
        if (blockedFor > 2.5) {
            blockedFor = 0;
            return startManoeuvre(x, y, heading, stopStation + 4);
        }
        return State.DRIVING;
    }

    // ---------------------------------------------------------------- ruta

    private int planHorizon(double speed) {
        return (int) Math.min(track.size - 1 - station, 26 + speed * speed / (2 * BRAKE) * 1.15);
    }

    private void prepareWorld() {
        world.refresh();
        for (Bump bump : bumps) world.boxes.add(bump.box);
    }

    /** Elige por que carril pasar en cada tile de adelante (programacion dinamica) y a que velocidad. */
    private void plan(double x, double y, double dirX, double dirY, double speed, double cruise) {
        prepareWorld();
        int horizon = planHorizon(speed), lanes = LANES * 2 + 1;
        int rows = horizon + 1;
        double[][] cost = new double[rows][lanes];
        double[][] room = new double[rows][lanes];
        int[][] from = new int[rows][lanes];
        double here = track.lateral(station, x, y);
        double slope = Math.tan(clamp(wrap(angle(track.dirX[station], track.dirY[station])
            - angle(dirX, dirY)), -1.0, 1.0)); // positivo: se va a la derecha
        int reach = 0;
        boolean edge = false;
        java.util.Arrays.fill(cost[0], Double.POSITIVE_INFINITY);
        int startLane = (int) clamp(Math.round(here / LANE_STEP) + LANES, 0, lanes - 1);
        cost[0][startLane] = 0;
        for (int i = 1; i < rows; i++) {
            int s = station + i;
            if (!world.loaded(track.x[s], track.y[s])) { edge = true; break; }
            boolean any = false;
            for (int j = 0; j < lanes; j++) {
                cost[i][j] = Double.POSITIVE_INFINITY;
                double best = Double.POSITIVE_INFINITY;
                int bestFrom = -1;
                for (int k = Math.max(0, j - 1); k <= Math.min(lanes - 1, j + 1); k++) {
                    double c = cost[i - 1][k];
                    if (Double.isInfinite(c)) continue;
                    c += k == j ? 0 : 0.5;
                    // Seguir el envion: cambiar de sentido el corrimiento cuesta.
                    if (i > 1) c += Math.abs((j - k) - (k - from[i - 1][k])) * 0.25;
                    else c += Math.abs((j - k) * LANE_STEP - clamp(slope, -0.5, 0.5)) * 0.5;
                    if (c < best) { best = c; bestFrom = k; }
                }
                if (bestFrom < 0) continue;
                double lane = (j - LANES) * LANE_STEP;
                double clear = world.clearance(track.x[s] - track.dirY[s] * lane, track.y[s] + track.dirX[s] * lane, SOFT);
                room[i][j] = clear;
                // Los primeros tiles ya los pisa el auto: ahi solo cuenta tocar.
                if (clear < (i <= 2 ? HALF_WIDTH * 0.8 : HARD)) continue;
                double c = best + lane * lane * 0.02 + Math.pow(SOFT - clear, 2) * 3;
                // Al cambiar de carril las puntas del auto barren mas ancho: mejor hacerlo antes de lo angosto.
                if (bestFrom != j) c += Math.max(0, 1.6 - clear) * 8;
                double out = Math.max(lane - (track.roomRight[s] - HALF_WIDTH), -lane - (track.roomLeft[s] - HALF_WIDTH));
                if (out > 0) c += 0.25 + out * 0.35;
                cost[i][j] = c;
                from[i][j] = bestFrom;
                any = true;
            }
            if (!any) break;
            reach = i;
        }
        stopStation = reach < rows - 1 && !edge ? station + reach : -1;

        double[] lane = new double[reach + 1];
        int j = 0;
        for (int k = 1; k < lanes; k++) if (cost[reach][k] < cost[reach][j]) j = k;
        double[] rooms = new double[reach + 1];
        for (int i = reach; i > 0; i--) {
            lane[i] = (j - LANES) * LANE_STEP;
            rooms[i] = room[i][j];
            j = from[i][j];
        }
        lane[0] = here;
        lane = Track.smooth(lane, 1.1, true);
        double[] px = new double[reach + 1], py = new double[reach + 1];
        for (int i = 0; i <= reach; i++) {
            int s = station + i;
            px[i] = track.x[s] - track.dirY[s] * lane[i];
            py[i] = track.y[s] + track.dirX[s] * lane[i];
        }
        planX = px;
        planY = py;

        // Velocidad: la de crucero, menos lo que pidan curvas, pasos angostos, el final y lo que corte el paso.
        double limit = cruise;
        for (int i = 1; i <= reach; i++) {
            double d = Math.max(0, i - 1.5);
            int a = Math.max(0, i - 2), b = Math.min(reach, i + 2);
            double v = cruise;
            if (b - a >= 3) {
                double bend = bend(px[a], py[a], px[i], py[i], px[b], py[b]);
                if (bend > 1e-4) v = Math.min(v, Math.max(2.5, Math.sqrt(SIDE / bend)));
            }
            if (rooms[i] < SOFT) v = Math.min(v, 3 + Math.max(0, rooms[i] - HARD) * 16);
            limit = Math.min(limit, Math.sqrt(v * v + 2 * BRAKE * d));
        }
        double free = stopStation >= 0 ? reach - HALF_LENGTH - 1.2 : edge ? reach - 6 : Double.POSITIVE_INFINITY;
        limit = Math.min(limit, Math.sqrt(2 * BRAKE * Math.max(0, free)));
        limit = Math.min(limit, Math.sqrt(2 * BRAKE * 0.7 * Math.max(0, remaining() - 0.8)));
        double error = Math.abs(wrap(angle(track.dirX[station], track.dirY[station]) - angle(dirX, dirY)));
        if (error > Math.toRadians(30)) limit = Math.min(limit, 3);
        planSpeed = limit < 0.35 ? 0 : Math.max(limit, 0.8);
    }

    /** Volante para pasar por el punto del plan que queda un poco adelante (persecucion pura). */
    private void pursue(double rearX, double rearY, double dirX, double dirY, double speed) {
        if (planX.length < 2) { steer = 0; return; }
        double reach = clamp(2.4 + 0.36 * Math.abs(speed), 2.9, 10);
        int i = 0;
        while (i < planX.length - 1 && Math.hypot(planX[i] - rearX, planY[i] - rearY) < reach) i++;
        double tx = planX[i], ty = planY[i];
        if (Math.hypot(tx - rearX, ty - rearY) < reach * 0.8) {
            // Se acaba el plan: seguir derecho en la direccion en que venia.
            int s = Math.min(track.size - 1, station + i);
            tx += track.dirX[s] * reach;
            ty += track.dirY[s] * reach;
        }
        steer = steerTo(rearX, rearY, dirX, dirY, tx, ty);
    }

    /** Angulo de rueda del arco que sale del eje trasero y pasa por el punto. Sirve igual marcha atras. */
    private static double steerTo(double rearX, double rearY, double dirX, double dirY, double tx, double ty) {
        double dx = tx - rearX, dy = ty - rearY, d2 = Math.max(0.25, dx * dx + dy * dy);
        double right = -dx * dirY + dy * dirX;
        return clamp(Math.atan(WHEELBASE * 2 * right / d2), -MAX_STEER, MAX_STEER);
    }

    // ---------------------------------------------------------------- trabado

    private void watchStuck(double x, double y, double dirX, double dirY, double speed, double dt) {
        stuckFor = targetSpeed > 0.7 && Math.abs(speed) < 0.35 ? stuckFor + dt : 0;
        if (stuckFor < 2.2) return;
        stuckFor = 0;
        // Algo que no figura en el mapa lo frena: se anota ahi un obstaculo por un rato y se busca otra salida.
        double front = (HALF_LENGTH + 0.6) * gear;
        bumps.add(new Bump(new Obstacles.Box(x + dirX * front, y + dirY * front, -dirY, dirX, 0.7, 0.3), clock + 25));
        prepareWorld();
        double heading = angle(dirX, dirY);
        manoeuvre = null;
        startManoeuvre(x, y, heading, station + 6);
    }

    // ---------------------------------------------------------------- maniobra

    private State startManoeuvre(double x, double y, double heading, int goal) {
        if (Math.abs(station - triesStation) > 10) { tries = 0; triesStation = station; }
        tries++;
        prepareWorld();
        targetSpeed = 0;
        blockedFor = 0;
        stopStation = -1;
        sincePlan = 1e9;
        manoeuvre = tries > 4 ? null : search(x - Math.sin(heading) * REAR, y - Math.cos(heading) * REAR, heading, goal);
        step = 0;
        stepFor = 0;
        return manoeuvre == null ? State.BLOCKED : State.DRIVING;
    }

    private static final double[] WHEELS = {0, -MAX_STEER / 2, MAX_STEER / 2, -MAX_STEER, MAX_STEER};
    private static final double STEP = 0.9;
    private static final double TIGHT = 0.12;    // margen minimo alrededor del auto en una maniobra
    private static final int TURNS = 32, MAX_NODES = 25000;

    private static final class Pose {
        double x, y, heading, cost, total;
        int gear;
        double wheel;
        Pose from;
    }

    /**
     * Busca como volver al trazado mas alla de goal. Primero mide por donde hay lugar (un mapa de distancias a
     * la meta en celdas de medio tile) y con eso guia la busqueda fina, que respeta el radio de giro del auto.
     */
    private List<double[]> search(double rearX, double rearY, double heading, int goal) {
        for (int radius : new int[] {32, 72}) {
            Guide guide = new Guide(rearX, rearY, radius, goal);
            if (guide.goals == 0 || Double.isInfinite(guide.at(rearX, rearY))) continue;
            List<double[]> found = search(rearX, rearY, heading, guide);
            if (found != null) return found;
        }
        return null;
    }

    /** Distancia por lugar transitable desde cada celda hasta el trazado libre de mas adelante. */
    private final class Guide {
        static final double CELL = 0.5;
        final int side, radius;
        final double x0, y0;
        final double[] far;
        final short[] exit; // rumbo del trazado en las celdas de meta, en grados; -1 si no es meta
        int goals;

        Guide(double cx, double cy, int radius, int goal) {
            this.radius = radius;
            side = (int) (radius * 2 / CELL);
            x0 = cx - radius;
            y0 = cy - radius;
            far = new double[side * side];
            exit = new short[side * side];
            java.util.Arrays.fill(far, Double.POSITIVE_INFINITY);
            java.util.Arrays.fill(exit, (short) -1);
            float[] room = new float[side * side];
            java.util.Arrays.fill(room, -1);
            PriorityQueue<double[]> queue = new PriorityQueue<>((a, b) -> Double.compare(a[0], b[0]));
            for (int s = goal; s < track.size && s <= goal + radius * 2; s++) {
                if (Math.max(Math.abs(track.x[s] - cx), Math.abs(track.y[s] - cy)) > radius - 3) continue;
                if (!world.loaded(track.x[s], track.y[s])) break;
                for (int k = 0; k < 7; k++) {
                    double lane = (k + 1) / 2 * (k % 2 == 0 ? 1 : -1);
                    int next = Math.min(track.size - 1, s + 5);
                    if (lane > Math.max(1, track.roomRight[s]) || -lane > Math.max(1, track.roomLeft[s])) continue;
                    double gx = track.x[s] - track.dirY[s] * lane, gy = track.y[s] + track.dirX[s] * lane;
                    if (!poseFree(gx, gy, track.dirX[s], track.dirY[s], TIGHT)) continue;
                    if (!poseFree(track.x[next] - track.dirY[next] * lane, track.y[next] + track.dirX[next] * lane,
                        track.dirX[next], track.dirY[next], TIGHT)) continue;
                    // La meta es para el eje trasero, que es lo que mueve la busqueda.
                    int cell = cell(gx - track.dirX[s] * REAR, gy - track.dirY[s] * REAR);
                    if (cell < 0 || exit[cell] >= 0) continue;
                    exit[cell] = (short) Math.floorMod(Math.round(Math.toDegrees(angle(track.dirX[s], track.dirY[s]))), 360);
                    far[cell] = 0;
                    queue.add(new double[] {0, cell});
                    goals++;
                }
            }
            while (!queue.isEmpty()) {
                double[] top = queue.poll();
                int cell = (int) top[1], cellX = cell % side, cellY = cell / side;
                if (top[0] > far[cell]) continue;
                for (int dx = -1; dx <= 1; dx++) {
                    for (int dy = -1; dy <= 1; dy++) {
                        int nx = cellX + dx, ny = cellY + dy;
                        if (dx == 0 && dy == 0 || nx < 0 || ny < 0 || nx >= side || ny >= side) continue;
                        int n = ny * side + nx;
                        if (room[n] < 0) {
                            double wx = x0 + (nx + 0.5) * CELL, wy = y0 + (ny + 0.5) * CELL;
                            room[n] = world.loaded(wx, wy) ? (float) world.clearance(wx, wy, SOFT) : 0;
                        }
                        boolean start = Math.hypot(x0 + (nx + 0.5) * CELL - cx, y0 + (ny + 0.5) * CELL - cy) < 2;
                        if (room[n] < HALF_WIDTH && !start) continue;
                        double c = top[0] + CELL * (dx != 0 && dy != 0 ? 1.4142 : 1) * (1 + (SOFT - room[n]) * 0.4);
                        if (c < far[n]) {
                            far[n] = c;
                            queue.add(new double[] {c, n});
                        }
                    }
                }
            }
        }

        int cell(double x, double y) {
            int cx = (int) Math.floor((x - x0) / CELL), cy = (int) Math.floor((y - y0) / CELL);
            return cx < 0 || cy < 0 || cx >= side || cy >= side ? -1 : cy * side + cx;
        }

        double at(double x, double y) {
            int cell = cell(x, y);
            return cell < 0 ? Double.POSITIVE_INFINITY : far[cell];
        }

        boolean reached(Pose pose) {
            if (pose.gear <= 0) return false; // que termine yendo para adelante
            int cx = (int) Math.floor((pose.x - x0) / CELL), cy = (int) Math.floor((pose.y - y0) / CELL);
            for (int dx = -2; dx <= 2; dx++) {
                for (int dy = -2; dy <= 2; dy++) {
                    int nx = cx + dx, ny = cy + dy;
                    if (nx < 0 || ny < 0 || nx >= side || ny >= side) continue;
                    int degrees = exit[ny * side + nx];
                    if (degrees >= 0 && Math.abs(wrap(Math.toRadians(degrees) - pose.heading)) < Math.toRadians(22)) return true;
                }
            }
            return false;
        }
    }

    private List<double[]> search(double rearX, double rearY, double heading, Guide guide) {
        PriorityQueue<Pose> open = new PriorityQueue<>((a, b) -> Double.compare(a.total, b.total));
        Map<Long, Double> seen = new HashMap<>();
        Pose start = new Pose();
        start.x = rearX;
        start.y = rearY;
        start.heading = heading;
        open.add(start);
        double startRoom = poseRoom(rearX, rearY, heading);
        int count = 0;
        while (!open.isEmpty() && count++ < MAX_NODES) {
            Pose pose = open.poll();
            if (guide.reached(pose)) return unwind(pose);
            if (pose.cost > seen.getOrDefault(poseKey(pose), Double.POSITIVE_INFINITY)) continue;
            for (int g = 1; g >= -1; g -= 2) {
                for (double wheel : WHEELS) {
                    Pose next = new Pose();
                    double turn = STEP * g / WHEELBASE * Math.tan(-wheel); // rumbo: crece hacia la izquierda
                    double middle = pose.heading + turn / 2;
                    next.x = pose.x + Math.sin(middle) * STEP * g;
                    next.y = pose.y + Math.cos(middle) * STEP * g;
                    next.heading = wrap(pose.heading + turn);
                    next.gear = g;
                    next.wheel = wheel;
                    double left = guide.at(next.x, next.y);
                    if (Double.isInfinite(left)) continue;
                    next.cost = pose.cost + STEP * (g < 0 ? 1.5 : 1) + (pose.gear != 0 && pose.gear != g ? 3 : 0)
                        + Math.abs(wheel - pose.wheel) * 0.3;
                    long key = poseKey(next);
                    if (next.cost >= seen.getOrDefault(key, Double.POSITIVE_INFINITY) - 1e-9) continue;
                    double room = poseRoom(next.x, next.y, next.heading);
                    // Si arranca tocando algo, puede salir mientras no se meta mas.
                    boolean near = Math.hypot(next.x - rearX, next.y - rearY) < 2.5;
                    if (room < TIGHT && !(near && room >= startRoom - 0.05)) continue;
                    next.cost += Math.max(0, 0.6 - room) * 0.8;
                    seen.put(key, next.cost);
                    next.total = next.cost + left * 1.15;
                    next.from = pose;
                    open.add(next);
                }
            }
        }
        return null;
    }

    private static long poseKey(Pose p) {
        long t = Math.floorMod(Math.round(p.heading / (2 * Math.PI) * TURNS), TURNS);
        return ((Math.round(p.x * 2) & 0xfffffL) << 28) ^ ((Math.round(p.y * 2) & 0xfffffL) << 7) ^ (t << 1)
            ^ (p.gear > 0 ? 1 : 0);
    }

    /** Lugar libre alrededor del auto entero (cuatro discos a lo largo), hasta 0.6. */
    private double poseRoom(double rearX, double rearY, double heading) {
        double sx = Math.sin(heading), sy = Math.cos(heading), best = 0.6;
        double slice = HALF_LENGTH / 4, disc = Math.hypot(HALF_WIDTH, slice);
        for (int i = -3; i <= 3; i += 2) {
            double at = REAR + i * slice;
            best = Math.min(best, world.clearance(rearX + sx * at, rearY + sy * at, disc + 0.6) - disc);
        }
        return best;
    }

    boolean poseFree(double x, double y, double dirX, double dirY, double margin) {
        return poseRoom(x - dirX * REAR, y - dirY * REAR, angle(dirX, dirY)) >= margin;
    }

    private static List<double[]> unwind(Pose pose) {
        List<double[]> out = new ArrayList<>();
        for (Pose p = pose; p != null; p = p.from) out.add(new double[] {p.x, p.y, p.heading, p.gear});
        Collections.reverse(out);
        if (out.size() > 1) out.get(0)[3] = out.get(1)[3];
        return out;
    }

    /** Sigue la maniobra: tramo por tramo, frenando del todo para cambiar de marcha. */
    private State drivePlan(double x, double y, double dirX, double dirY, double speed, double dt) {
        double rearX = x - dirX * REAR, rearY = y - dirY * REAR;
        stepFor += dt;
        int size = manoeuvre.size(), leg = (int) manoeuvre.get(Math.min(step + 1, size - 1))[3], end = step;
        while (end + 1 < size && (int) manoeuvre.get(end + 1)[3] == leg) end++;
        // Avanza al punto mas cercano dentro del tramo.
        int close = step;
        double best = Double.POSITIVE_INFINITY;
        for (int i = step; i <= Math.min(end, step + 4); i++) {
            double d = Math.hypot(manoeuvre.get(i)[0] - rearX, manoeuvre.get(i)[1] - rearY);
            if (d < best) { best = d; close = i; }
        }
        if (close > step) { step = close; stepFor = 0; }
        if (best > 2 || stepFor > 12) {
            manoeuvre = null;
            sincePlan = 1e9;
            targetSpeed = 0;
            return State.DRIVING;
        }
        double[] goal = manoeuvre.get(end);
        double along = ((goal[0] - rearX) * dirX + (goal[1] - rearY) * dirY) * leg;
        gear = leg;
        if (step >= end - 1 && along < 0.35) {
            targetSpeed = 0;
            if (end >= size - 1) {
                manoeuvre = null;
                sincePlan = 1e9;
            } else if (Math.abs(speed) < 0.3) {
                step = end;
                stepFor = 0;
                steer = 0;
            }
            return State.DRIVING;
        }
        int ahead = step;
        while (ahead < end && Math.hypot(manoeuvre.get(ahead)[0] - rearX, manoeuvre.get(ahead)[1] - rearY) < 1.9) ahead++;
        double tx = manoeuvre.get(ahead)[0], ty = manoeuvre.get(ahead)[1];
        if (ahead == end && Math.hypot(tx - rearX, ty - rearY) < 1.9) {
            tx += Math.sin(goal[2]) * leg * 1.2;
            ty += Math.cos(goal[2]) * leg * 1.2;
        }
        steer = steerTo(rearX, rearY, dirX, dirY, tx, ty);
        double left = Math.max(0, along) + Math.max(0, end - step - 2) * STEP;
        // Si por un rato va derecho y para adelante no hace falta ir a paso de hombre.
        double turn = 0;
        for (int i = step; i < Math.min(end, step + 9); i++) {
            turn = Math.max(turn, Math.abs(wrap(manoeuvre.get(i + 1)[2] - manoeuvre.get(i)[2])));
        }
        double top = leg > 0 && end - step > 9 && turn < 0.2 ? 5 : 2.4;
        targetSpeed = end >= size - 1 ? top : Math.min(top, 0.8 + Math.sqrt(2 * 1.2 * left) * 0.7);
        return State.DRIVING;
    }

    // ---------------------------------------------------------------- salto

    /** Primera estacion despues del corte donde el auto entra y puede seguir: {estacion, x, y}. null si no hay. */
    double[] beyond(int minAhead, int maxAhead) {
        prepareWorld();
        for (int s = station + minAhead; s <= Math.min(track.size - 1, station + maxAhead); s++) {
            if (!world.loaded(track.x[s], track.y[s])) return null;
            for (int j = 0; j <= 16; j++) {
                double lane = (j + 1) / 2 * (j % 2 == 0 ? 0.5 : -0.5);
                double px = track.x[s] - track.dirY[s] * lane, py = track.y[s] + track.dirX[s] * lane;
                if (!poseFree(px, py, track.dirX[s], track.dirY[s], 0.3)) continue;
                int t = Math.min(track.size - 1, s + 5);
                if (!poseFree(track.x[t] - track.dirY[t] * lane, track.y[t] + track.dirX[t] * lane,
                        track.dirX[t], track.dirY[t], 0.15)) continue;
                return new double[] {s, px, py};
            }
        }
        return null;
    }

    void jumped(int station) {
        this.station = station;
        manoeuvre = null;
        sincePlan = 1e9;
        blockedFor = stuckFor = 0;
        tries = 0;
        triesStation = -1000;
        bumps.clear();
        targetSpeed = 0;
        steer = 0;
    }

    // ---------------------------------------------------------------- cuentas

    /** Rumbo como en el juego: 0 mira a +y y crece hacia +x (o sea, hacia la izquierda del que maneja). */
    static double angle(double dirX, double dirY) { return Math.atan2(dirX, dirY); }

    static double wrap(double a) {
        while (a > Math.PI) a -= 2 * Math.PI;
        while (a < -Math.PI) a += 2 * Math.PI;
        return a;
    }

    static double clamp(double v, double lo, double hi) { return Math.max(lo, Math.min(hi, v)); }

    private static double bend(double ax, double ay, double bx, double by, double cx, double cy) {
        double ab = Math.hypot(bx - ax, by - ay), bc = Math.hypot(cx - bx, cy - by), ca = Math.hypot(ax - cx, ay - cy);
        double area2 = Math.abs((bx - ax) * (cy - ay) - (by - ay) * (cx - ax));
        double p = ab * bc * ca;
        return p < 1e-9 ? 0 : 2 * area2 / p;
    }
}
