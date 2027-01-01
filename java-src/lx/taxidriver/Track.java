package lx.taxidriver;

import java.util.ArrayList;
import java.util.List;

/**
 * Trazado que sigue el taxi: un punto por tile, por el carril derecho y con las esquinas redondeadas.
 * No usa clases del juego.
 */
final class Track {
    private static final double CORNER = 3.0;     // sigma del redondeo, en tiles
    private static final double MAX_OFFSET = 2.0; // cuanto se aparta del centro de la calle

    final int size;
    final double[] x, y;
    final double[] dirX, dirY;
    /** Distancia del trazado al borde derecho e izquierdo de la calzada. */
    final double[] roomRight, roomLeft;

    private Track(int size) {
        this.size = size;
        x = new double[size];
        y = new double[size];
        dirX = new double[size];
        dirY = new double[size];
        roomRight = new double[size];
        roomLeft = new double[size];
    }

    double length() { return size - 1; }

    /** path: lista de {x, y, ancho de calle}. */
    static Track from(List<double[]> path) {
        double total = 0;
        for (int i = 1; i < path.size(); i++) total += gap(path.get(i - 1), path.get(i));
        int n = Math.max(2, (int) Math.round(total) + 1);
        double step = total / (n - 1);
        double[] cx = new double[n], cy = new double[n], width = new double[n];
        int leg = 1;
        double start = 0;
        for (int i = 0; i < n; i++) {
            double at = i * step;
            while (leg < path.size() - 1 && start + gap(path.get(leg - 1), path.get(leg)) < at) {
                start += gap(path.get(leg - 1), path.get(leg));
                leg++;
            }
            double[] a = path.get(leg - 1), b = path.get(leg);
            double length = gap(a, b), t = length == 0 ? 0 : Math.min(1, (at - start) / length);
            cx[i] = a[0] + (b[0] - a[0]) * t;
            cy[i] = a[1] + (b[1] - a[1]) * t;
            width[i] = b[2] > 0 ? b[2] : a[2];
        }
        cx = smooth(cx, CORNER, true);
        cy = smooth(cy, CORNER, true);
        width = smooth(width, 4, false);

        Track track = new Track(n);
        double[] offset = new double[n];
        for (int i = 0; i < n; i++) {
            // Al empezar y al terminar va por el centro: ahi se sube y se baja la gente, y no roza el cordon.
            double ends = Math.min(1, Math.min(i, n - 1 - i) / 12.0);
            offset[i] = Math.min(MAX_OFFSET, Math.max(0, width[i] / 4 - 0.1)) * ends;
        }
        offset = smooth(offset, 3, false);
        for (int i = 0; i < n; i++) {
            int a = Math.max(0, i - 1), b = Math.min(n - 1, i + 1);
            double dx = cx[b] - cx[a], dy = cy[b] - cy[a], d = Math.max(1e-9, Math.hypot(dx, dy));
            track.x[i] = cx[i] - dy / d * offset[i];
            track.y[i] = cy[i] + dx / d * offset[i];
        }
        for (int i = 0; i < n; i++) {
            int a = Math.max(0, i - 1), b = Math.min(n - 1, i + 1);
            double dx = track.x[b] - track.x[a], dy = track.y[b] - track.y[a], d = Math.hypot(dx, dy);
            if (d < 1e-6 && i > 0) {
                track.dirX[i] = track.dirX[i - 1];
                track.dirY[i] = track.dirY[i - 1];
            } else {
                track.dirX[i] = dx / Math.max(1e-9, d);
                track.dirY[i] = dy / Math.max(1e-9, d);
            }
            track.roomRight[i] = width[i] / 2 - offset[i];
            track.roomLeft[i] = width[i] / 2 + offset[i];
        }
        return track;
    }

    /**
     * La ruta now hasta un poco adelante de station, seguida de la que va de ahi a target. null si la nueva arranca
     * para atras o si no queda lugar para desviarse.
     */
    static List<double[]> divert(List<double[]> now, Track track, int station, double speed, RoadNet net, RoadNet.Place target) {
        int ahead = station + 30 + (int) Math.ceil(speed * speed / 5);
        if (ahead > track.size - 15) return null;
        double total = 0;
        for (int i = 1; i < now.size(); i++) total += gap(now.get(i - 1), now.get(i));
        double step = total / track.length(), from = Math.max(0, station - 16) * step, to = ahead * step, at = 0;
        List<double[]> path = new ArrayList<>();
        double[] end = null;
        for (int i = 1; i < now.size() && end == null; i++) {
            double[] a = now.get(i - 1), b = now.get(i);
            double length = gap(a, b);
            if (length < 1e-9) continue;
            if (at + length > from) {
                if (path.isEmpty()) path.add(between(a, b, (from - at) / length));
                if (at + length >= to) end = between(a, b, (to - at) / length);
                path.add(end != null ? end : b);
            }
            at += length;
        }
        if (end == null) return null;
        double dx = track.dirX[ahead], dy = track.dirY[ahead];
        RoadNet.Place origin = net.nearest(end[0], end[1], 3);
        List<double[]> rest = origin == null ? null : net.route(origin, target, dx, dy, 400);
        if (rest == null) return null;
        for (int i = 1; i < rest.size(); i++) { // ni de entrada ni en la esquina siguiente: dar la vuelta es con el auto quieto
            double[] a = rest.get(i - 1), b = rest.get(i);
            double length = gap(a, b);
            if (length < 0.5) continue;
            double nx = (b[0] - a[0]) / length, ny = (b[1] - a[1]) / length;
            if (nx * dx + ny * dy < -0.7) return null;
            dx = nx;
            dy = ny;
        }
        path.addAll(rest.subList(1, rest.size()));
        return path;
    }

    private static double[] between(double[] a, double[] b, double t) {
        t = Math.max(0, Math.min(1, t));
        return new double[] {a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, b[2] > 0 ? b[2] : a[2]};
    }

    private static double gap(double[] a, double[] b) { return Math.hypot(a[0] - b[0], a[1] - b[1]); }

    /** Suavizado gaussiano. Con pinned, las puntas quedan donde estaban. */
    static double[] smooth(double[] v, double sigma, boolean pinned) {
        int reach = (int) Math.ceil(sigma * 3), n = v.length;
        double[] kernel = new double[reach + 1], out = new double[n];
        for (int k = 0; k <= reach; k++) kernel[k] = Math.exp(-k * k / (2 * sigma * sigma));
        for (int i = 0; i < n; i++) {
            int r = pinned ? Math.min(reach, Math.min(i, n - 1 - i)) : reach;
            double sum = 0, weight = 0;
            for (int k = -r; k <= r; k++) {
                int j = i + k;
                if (j < 0 || j >= n) continue;
                sum += v[j] * kernel[Math.abs(k)];
                weight += kernel[Math.abs(k)];
            }
            out[i] = sum / weight;
        }
        return out;
    }

    /** Estacion mas cercana a un punto, buscando alrededor de la ultima conocida. */
    int nearest(double px, double py, int around, int back, int ahead) {
        int best = Math.max(0, Math.min(size - 1, around));
        double bestD = Double.POSITIVE_INFINITY;
        for (int i = Math.max(0, around - back); i <= Math.min(size - 1, around + ahead); i++) {
            double d = (x[i] - px) * (x[i] - px) + (y[i] - py) * (y[i] - py);
            if (d < bestD) { bestD = d; best = i; }
        }
        return best;
    }

    /** Cuanto a la derecha del trazado esta un punto (negativo: a la izquierda). */
    double lateral(int i, double px, double py) {
        return -(px - x[i]) * dirY[i] + (py - y[i]) * dirX[i];
    }
}
