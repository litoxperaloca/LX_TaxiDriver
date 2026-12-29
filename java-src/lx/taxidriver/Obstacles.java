package lx.taxidriver;

import java.util.ArrayList;
import java.util.List;

/** Que tan lejos esta un punto del obstaculo mas cercano. No usa clases del juego. */
final class Obstacles {
    static final int SOLID = 1, POLE = 2, WALL_N = 4, WALL_W = 8, WALL_S = 16, WALL_E = 32, UNLOADED = 64;

    /** Que hay en un tile: combinacion de las marcas de arriba, 0 si se puede pasar. */
    interface Terrain {
        int at(int x, int y);

        /** Agrega lo que se mueve o no ocupa tiles enteros: autos, gente. */
        default void boxes(List<Box> out) { }
    }

    /** Caja orientada: centro, direccion del largo, medio largo y medio ancho. */
    record Box(double x, double y, double dx, double dy, double halfLength, double halfWidth) {
        double distance(double px, double py) {
            double along = Math.abs((px - x) * dx + (py - y) * dy) - halfLength;
            double across = Math.abs((py - y) * dx - (px - x) * dy) - halfWidth;
            return Math.hypot(Math.max(0, along), Math.max(0, across));
        }
    }

    private static final int SIZE = 256;
    private final Terrain terrain;
    private final int[] codes = new int[SIZE * SIZE];
    private final long[] owner = new long[SIZE * SIZE];
    private final int[] stamp = new int[SIZE * SIZE];
    private int now = 1;
    final List<Box> boxes = new ArrayList<>();

    Obstacles(Terrain terrain) { this.terrain = terrain; }

    /** Olvida lo leido: los tiles y las cajas se vuelven a mirar. */
    void refresh() {
        now++;
        boxes.clear();
        terrain.boxes(boxes);
    }

    int tile(int x, int y) {
        int i = (x & (SIZE - 1)) + (y & (SIZE - 1)) * SIZE;
        long key = ((long) x << 32) ^ (y & 0xffffffffL);
        if (stamp[i] != now || owner[i] != key) {
            codes[i] = terrain.at(x, y);
            owner[i] = key;
            stamp[i] = now;
        }
        return codes[i];
    }

    boolean loaded(double x, double y) {
        return (tile((int) Math.floor(x), (int) Math.floor(y)) & UNLOADED) == 0;
    }

    /** Distancia al obstaculo mas cercano, o max si no hay ninguno mas cerca. */
    double clearance(double px, double py, double max) {
        double best = max;
        int x1 = (int) Math.floor(px + max), y1 = (int) Math.floor(py + max);
        for (int tx = (int) Math.floor(px - max); tx <= x1; tx++) {
            for (int ty = (int) Math.floor(py - max); ty <= y1; ty++) {
                int code = tile(tx, ty) & ~UNLOADED;
                if (code == 0) continue;
                if ((code & SOLID) != 0) best = Math.min(best, rect(px, py, tx, ty, tx + 1, ty + 1));
                if ((code & POLE) != 0) best = Math.min(best, rect(px, py, tx + 0.2, ty + 0.2, tx + 0.8, ty + 0.8));
                if ((code & WALL_N) != 0) best = Math.min(best, rect(px, py, tx, ty, tx + 1, ty + 0.1));
                if ((code & WALL_W) != 0) best = Math.min(best, rect(px, py, tx, ty, tx + 0.1, ty + 1));
                if ((code & WALL_S) != 0) best = Math.min(best, rect(px, py, tx, ty + 0.9, tx + 1, ty + 1));
                if ((code & WALL_E) != 0) best = Math.min(best, rect(px, py, tx + 0.9, ty, tx + 1, ty + 1));
            }
        }
        for (Box box : boxes) best = Math.min(best, box.distance(px, py));
        return best;
    }

    private static double rect(double px, double py, double x0, double y0, double x1, double y1) {
        double dx = Math.max(Math.max(x0 - px, 0), px - x1), dy = Math.max(Math.max(y0 - py, 0), py - y1);
        return Math.sqrt(dx * dx + dy * dy);
    }
}
