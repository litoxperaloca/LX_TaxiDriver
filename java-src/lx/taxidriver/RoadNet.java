package lx.taxidriver;

import java.io.InputStream;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.PriorityQueue;
import java.util.Random;
import java.util.Set;
import javax.xml.parsers.DocumentBuilderFactory;
import org.w3c.dom.Element;
import org.w3c.dom.Node;
import org.w3c.dom.NodeList;

/**
 * Red de calles armada con los streets.xml de los mapas activos.
 * No usa clases del juego: se prueba fuera de el (ver _tests).
 *
 * Las coordenadas son tiles del mundo. Las calles son lineas por el centro de la calzada; dos calles se
 * conectan donde se cruzan o donde la punta de una llega a tocar la calzada de la otra.
 */
final class RoadNet {
    /** Lugar sobre la red: un punto de una arista. */
    record Place(int edge, double t, double x, double y, double dist, String street) { }

    private static final int CELL = 32;
    private static final double JOIN_GAP = 3;

    private static final class Street {
        String name;
        double width;
        double[] x, y;
    }

    private final List<Street> streets = new ArrayList<>();
    private final List<double[]> nodes = new ArrayList<>();
    private final List<int[]> edges = new ArrayList<>();      // {nodoA, nodoB, calle o -1 si es una union}
    private final List<double[]> edgeInfo = new ArrayList<>(); // {largo, ancho, costo}
    private int[][] adjacency = new int[0][];
    private int[] component = new int[0];
    private int mainComponent = -1;
    private final Map<Long, int[]> edgeCells = new HashMap<>();

    int streetCount() { return streets.size(); }
    int nodeCount() { return nodes.size(); }
    int edgeCount() { return edges.size(); }

    double totalLength(boolean onlyMain) {
        double sum = 0;
        for (int e = 0; e < edges.size(); e++) {
            if (!onlyMain || component[edges.get(e)[0]] == mainComponent) sum += edgeInfo.get(e)[0];
        }
        return sum;
    }

    // ---------------------------------------------------------------- lectura

    /** Suma las calles de un streets.xml. Las vias de tren no son calles. */
    void read(InputStream in) throws Exception {
        DocumentBuilderFactory factory = DocumentBuilderFactory.newInstance();
        factory.setFeature("http://apache.org/xml/features/disallow-doctype-decl", true);
        NodeList list = factory.newDocumentBuilder().parse(in).getElementsByTagName("street");
        for (int i = 0; i < list.getLength(); i++) {
            Element element = (Element) list.item(i);
            String name = element.getAttribute("name");
            String lower = name.toLowerCase(Locale.ROOT);
            if (lower.contains("railroad") || lower.endsWith("branch line")) continue;
            List<double[]> points = new ArrayList<>();
            NodeList children = element.getElementsByTagName("point");
            for (int k = 0; k < children.getLength(); k++) {
                Node child = children.item(k);
                double px = Double.parseDouble(((Element) child).getAttribute("x"));
                double py = Double.parseDouble(((Element) child).getAttribute("y"));
                double[] last = points.isEmpty() ? null : points.get(points.size() - 1);
                if (last == null || last[0] != px || last[1] != py) points.add(new double[] {px, py});
            }
            if (points.size() < 2) continue;
            Street street = new Street();
            street.name = name;
            street.width = parse(element.getAttribute("width"), 6);
            street.x = points.stream().mapToDouble(p -> p[0]).toArray();
            street.y = points.stream().mapToDouble(p -> p[1]).toArray();
            streets.add(street);
        }
    }

    private static double parse(String text, double fallback) {
        try {
            return Double.parseDouble(text);
        } catch (NumberFormatException ex) {
            return fallback;
        }
    }

    // ---------------------------------------------------------------- grafo

    private record Cut(double t, int node) { }

    void build() {
        List<int[]> segments = new ArrayList<>(); // {calle, indice del tramo}
        Map<Long, List<Integer>> grid = new HashMap<>();
        for (int s = 0; s < streets.size(); s++) {
            Street street = streets.get(s);
            for (int k = 0; k + 1 < street.x.length; k++) {
                int id = segments.size();
                segments.add(new int[] {s, k});
                for (long key : cellsOf(street.x[k], street.y[k], street.x[k + 1], street.y[k + 1])) {
                    grid.computeIfAbsent(key, c -> new ArrayList<>()).add(id);
                }
            }
        }
        List<List<Cut>> cuts = new ArrayList<>();
        for (int i = 0; i < segments.size(); i++) cuts.add(new ArrayList<>());

        findCrossings(segments, grid, cuts);
        List<double[]> joins = joinEndpoints(segments, grid, cuts); // {nodoA, nodoB, distancia, ancho}

        int seg = 0;
        for (int s = 0; s < streets.size(); s++) {
            Street street = streets.get(s);
            int previous = addNode(street.x[0], street.y[0]);
            for (int k = 0; k + 1 < street.x.length; k++, seg++) {
                List<Cut> list = cuts.get(seg);
                list.sort((a, b) -> Double.compare(a.t, b.t));
                for (Cut cut : list) {
                    addEdge(previous, cut.node, s, street.width);
                    previous = cut.node;
                }
                int end = addNode(street.x[k + 1], street.y[k + 1]);
                addEdge(previous, end, s, street.width);
                previous = end;
            }
        }
        for (double[] join : joins) addEdge((int) join[0], (int) join[1], -1, join[3]);
        index();
    }

    private void findCrossings(List<int[]> segments, Map<Long, List<Integer>> grid, List<List<Cut>> cuts) {
        Set<Long> seen = new HashSet<>();
        for (List<Integer> cell : grid.values()) {
            for (int i = 0; i < cell.size(); i++) {
                for (int j = i + 1; j < cell.size(); j++) {
                    int a = Math.min(cell.get(i), cell.get(j)), b = Math.max(cell.get(i), cell.get(j));
                    if (segments.get(a)[0] == segments.get(b)[0] || !seen.add(((long) a << 32) | b)) continue;
                    double[] p = ends(segments.get(a)), q = ends(segments.get(b));
                    double dx = p[2] - p[0], dy = p[3] - p[1], ex = q[2] - q[0], ey = q[3] - q[1];
                    double det = dx * ey - dy * ex;
                    if (Math.abs(det) < 1e-9) continue;
                    double t = ((q[0] - p[0]) * ey - (q[1] - p[1]) * ex) / det;
                    double u = ((q[0] - p[0]) * dy - (q[1] - p[1]) * dx) / det;
                    if (t < -1e-6 || t > 1 + 1e-6 || u < -1e-6 || u > 1 + 1e-6) continue;
                    int node = addNode(p[0] + t * dx, p[1] + t * dy);
                    cuts.get(a).add(new Cut(t, node));
                    cuts.get(b).add(new Cut(u, node));
                }
            }
        }
    }

    /** Une cada punta de calle con las calles vecinas cuya calzada alcanza. */
    private List<double[]> joinEndpoints(List<int[]> segments, Map<Long, List<Integer>> grid, List<List<Cut>> cuts) {
        List<double[]> joins = new ArrayList<>();
        int first = 0;
        for (int s = 0; s < streets.size(); s++) {
            Street street = streets.get(s);
            int last = first + street.x.length - 2;
            for (int side = 0; side < 2; side++) {
                int index = side == 0 ? 0 : street.x.length - 1;
                double x = street.x[index], y = street.y[index];
                Map<Integer, double[]> best = new HashMap<>(); // calle vecina -> {distancia, tramo, t, x, y}
                for (int other : grid.getOrDefault(key(cell(x), cell(y)), List.of())) {
                    int[] segment = segments.get(other);
                    if (segment[0] == s) continue;
                    double[] e = ends(segment);
                    double t = project(x, y, e[0], e[1], e[2], e[3]);
                    double px = e[0] + t * (e[2] - e[0]), py = e[1] + t * (e[3] - e[1]);
                    double d = Math.hypot(px - x, py - y);
                    if (d > Math.max(street.width, streets.get(segment[0]).width) / 2 + JOIN_GAP) continue;
                    double[] known = best.get(segment[0]);
                    if (known == null || d < known[0]) best.put(segment[0], new double[] {d, other, t, px, py});
                }
                if (best.isEmpty()) continue;
                int node = addNode(x, y);
                cuts.get(side == 0 ? first : last).add(new Cut(side, node));
                for (double[] b : best.values()) {
                    int touch = addNode(b[3], b[4]);
                    cuts.get((int) b[1]).add(new Cut(b[2], touch));
                    joins.add(new double[] {node, touch, b[0], street.width});
                }
            }
            first = last + 1;
        }
        return joins;
    }

    private double[] ends(int[] segment) {
        Street s = streets.get(segment[0]);
        int k = segment[1];
        return new double[] {s.x[k], s.y[k], s.x[k + 1], s.y[k + 1]};
    }

    private int addNode(double x, double y) {
        nodes.add(new double[] {x, y});
        return nodes.size() - 1;
    }

    private void addEdge(int a, int b, int street, double width) {
        double[] p = nodes.get(a), q = nodes.get(b);
        double length = Math.hypot(p[0] - q[0], p[1] - q[1]);
        // Entre dos caminos de largo parecido conviene el mas ancho: los de tierra van entre arboles.
        double factor = width <= 3 ? 1.25 : width <= 4 ? 1.12 : width <= 5 ? 1.03 : 1;
        edges.add(new int[] {a, b, street});
        edgeInfo.add(new double[] {length, width, length * factor});
    }

    private void index() {
        int n = nodes.size();
        int[] degree = new int[n];
        for (int[] e : edges) { degree[e[0]]++; degree[e[1]]++; }
        adjacency = new int[n][];
        for (int i = 0; i < n; i++) adjacency[i] = new int[degree[i]];
        Arrays.fill(degree, 0);
        Map<Long, List<Integer>> cells = new HashMap<>();
        for (int e = 0; e < edges.size(); e++) {
            int[] edge = edges.get(e);
            adjacency[edge[0]][degree[edge[0]]++] = e;
            adjacency[edge[1]][degree[edge[1]]++] = e;
            double[] p = nodes.get(edge[0]), q = nodes.get(edge[1]);
            for (long key : cellsOf(p[0], p[1], q[0], q[1])) cells.computeIfAbsent(key, c -> new ArrayList<>()).add(e);
        }
        edgeCells.clear();
        cells.forEach((key, list) -> edgeCells.put(key, list.stream().mapToInt(Integer::intValue).toArray()));

        component = new int[n];
        Arrays.fill(component, -1);
        double bestLength = -1;
        int[] stack = new int[n];
        for (int start = 0, id = 0; start < n; start++) {
            if (component[start] >= 0) continue;
            double length = 0;
            int top = 0;
            stack[top++] = start;
            component[start] = id;
            while (top > 0) {
                int node = stack[--top];
                for (int e : adjacency[node]) {
                    length += edgeInfo.get(e)[0];
                    int other = other(e, node);
                    if (component[other] < 0) { component[other] = id; stack[top++] = other; }
                }
            }
            if (length > bestLength) { bestLength = length; mainComponent = id; }
            id++;
        }
    }

    private int other(int edge, int node) {
        int[] e = edges.get(edge);
        return e[0] == node ? e[1] : e[0];
    }

    // ---------------------------------------------------------------- consultas

    /** El punto de la red principal mas cercano, o null si no hay ninguno a menos de maxDist. */
    Place nearest(double x, double y, double maxDist) {
        Place best = null;
        int reach = (int) Math.ceil(maxDist / CELL);
        for (int ring = 0; ring <= reach; ring++) {
            if (best != null && best.dist < (ring - 1) * CELL) break;
            for (int cx = -ring; cx <= ring; cx++) {
                for (int cy = -ring; cy <= ring; cy++) {
                    if (Math.max(Math.abs(cx), Math.abs(cy)) != ring) continue;
                    int[] list = edgeCells.get(key(cell(x) + cx, cell(y) + cy));
                    if (list == null) continue;
                    for (int e : list) {
                        int[] edge = edges.get(e);
                        if (edge[2] < 0 || component[edge[0]] != mainComponent) continue;
                        double[] p = nodes.get(edge[0]), q = nodes.get(edge[1]);
                        double t = project(x, y, p[0], p[1], q[0], q[1]);
                        double px = p[0] + t * (q[0] - p[0]), py = p[1] + t * (q[1] - p[1]);
                        double d = Math.hypot(px - x, py - y);
                        if (d <= maxDist && (best == null || d < best.dist)) {
                            best = new Place(e, t, px, py, d, streets.get(edge[2]).name);
                        }
                    }
                }
            }
        }
        return best;
    }

    /** Costo por calle desde un punto hasta cada nodo (dist) y por donde se llega (from: arista). */
    private final class Field {
        final double[] cost = new double[nodes.size()];
        final double[] length = new double[nodes.size()];
        final int[] from = new int[nodes.size()];

        Field(Place origin, double headX, double headY, double turnPenalty) {
            Arrays.fill(cost, Double.POSITIVE_INFINITY);
            Arrays.fill(from, -1);
            int[] edge = edges.get(origin.edge);
            double[] info = edgeInfo.get(origin.edge);
            PriorityQueue<double[]> queue = new PriorityQueue<>((a, b) -> Double.compare(a[0], b[0]));
            for (int side = 0; side < 2; side++) {
                int node = edge[side];
                double part = side == 0 ? origin.t : 1 - origin.t;
                double[] p = nodes.get(node);
                double turn = (p[0] - origin.x) * headX + (p[1] - origin.y) * headY < -1e-6 ? turnPenalty : 0;
                double c = part * info[2] + turn;
                if (c < cost[node]) {
                    cost[node] = c;
                    length[node] = part * info[0];
                    from[node] = origin.edge;
                    queue.add(new double[] {c, node});
                }
            }
            while (!queue.isEmpty()) {
                double[] top = queue.poll();
                int node = (int) top[1];
                if (top[0] > cost[node]) continue;
                for (int e : adjacency[node]) {
                    int next = other(e, node);
                    double c = top[0] + edgeInfo.get(e)[2];
                    if (c < cost[next]) {
                        cost[next] = c;
                        length[next] = length[node] + edgeInfo.get(e)[0];
                        from[next] = e;
                        queue.add(new double[] {c, next});
                    }
                }
            }
        }

        /** Largo hasta un punto; infinito si no se llega. */
        double lengthTo(Place origin, Place target) {
            if (target.edge == origin.edge) return Math.abs(target.t - origin.t) * edgeInfo.get(target.edge)[0];
            return length[entry(target)] + partTo(target, entry(target));
        }

        int entry(Place target) {
            int[] e = edges.get(target.edge);
            double[] info = edgeInfo.get(target.edge);
            return cost[e[0]] + target.t * info[2] <= cost[e[1]] + (1 - target.t) * info[2] ? e[0] : e[1];
        }

        double partTo(Place target, int node) {
            double part = edges.get(target.edge)[0] == node ? target.t : 1 - target.t;
            return part * edgeInfo.get(target.edge)[0];
        }
    }

    /** Distancia por calle desde un punto a varios. Infinito si no hay camino. */
    double[] distances(Place origin, List<Place> targets) {
        Field field = new Field(origin, 0, 0, 0);
        double[] out = new double[targets.size()];
        for (int i = 0; i < out.length; i++) {
            Place target = targets.get(i);
            out[i] = target == null ? Double.POSITIVE_INFINITY : field.lengthTo(origin, target);
        }
        return out;
    }

    /**
     * Camino mas corto como lista de {x, y, ancho}. El rumbo (headX, headY) del auto suma turnPenalty si hay
     * que salir para atras: asi da la vuelta a la manzana cuando es casi lo mismo. null si no hay camino.
     */
    List<double[]> route(Place origin, Place target, double headX, double headY, double turnPenalty) {
        List<double[]> path = new ArrayList<>();
        double originWidth = edgeInfo.get(origin.edge)[1], targetWidth = edgeInfo.get(target.edge)[1];
        boolean behind = (target.x - origin.x) * headX + (target.y - origin.y) * headY < -1e-6;
        Field field = new Field(origin, headX, headY, turnPenalty);
        int node = field.entry(target);
        double around = field.cost[node] + partCost(target, node);
        if (target.edge == origin.edge
                && Math.abs(target.t - origin.t) * edgeInfo.get(target.edge)[2] + (behind ? turnPenalty : 0) <= around) {
            path.add(new double[] {origin.x, origin.y, originWidth});
            path.add(new double[] {target.x, target.y, targetWidth});
            return path;
        }
        if (Double.isInfinite(around)) return null;
        path.add(new double[] {target.x, target.y, targetWidth});
        for (int guard = 0; guard <= nodes.size(); guard++) {
            int e = field.from[node];
            double[] p = nodes.get(node);
            path.add(new double[] {p[0], p[1], edgeInfo.get(e)[1]});
            if (e == origin.edge && field.length[node] <= partTo(origin, node) + 1e-9) break;
            node = other(e, node);
        }
        path.add(new double[] {origin.x, origin.y, originWidth});
        java.util.Collections.reverse(path);
        return path;
    }

    private double partCost(Place place, int node) {
        double part = edges.get(place.edge)[0] == node ? place.t : 1 - place.t;
        return part * edgeInfo.get(place.edge)[2];
    }

    private double partTo(Place place, int node) {
        double part = edges.get(place.edge)[0] == node ? place.t : 1 - place.t;
        return part * edgeInfo.get(place.edge)[0];
    }

    /**
     * Un punto al azar de la red a entre min y max tiles de calle del destino y a por lo menos clear en linea
     * recta. Si no hay, el mas lejano que exista. null si la red no llega a ningun lado.
     */
    Place randomAround(Place target, double min, double max, double clear, Random random) {
        Field field = new Field(target, 0, 0, 0);
        double span = Math.max(0, max - min), wanted = random.nextDouble();
        for (int n = 0; n < 14; n++) { // diez distancias dentro de lo pedido y, si ninguna sirve, mas cortas
            double d = n < 10 ? min + (wanted + n * 0.1) % 1 * span : min * (0.9 - 0.15 * (n - 10));
            List<Place> options = new ArrayList<>();
            for (int e = 0; e < edges.size(); e++) {
                int[] edge = edges.get(e);
                if (edge[2] < 0 || edgeInfo.get(e)[1] < 5) continue; // no aparece en un camino de tierra
                for (int side = 0; side < 2; side++) {
                    double at = field.length[edge[side]];
                    double length = edgeInfo.get(e)[0];
                    if (Double.isInfinite(field.cost[edge[side]]) || at > d || at + length <= d) continue;
                    if (field.length[edge[1 - side]] < d) continue;
                    if (e == target.edge) continue; // ahi se mide directo, abajo
                    double t = (d - at) / length;
                    Place place = placeOn(e, side == 0 ? t : 1 - t);
                    if (Math.hypot(place.x - target.x, place.y - target.y) >= clear) options.add(place);
                }
                if (e != target.edge || d < clear) continue;
                double step = d / edgeInfo.get(e)[0];
                if (target.t + step <= 1) options.add(placeOn(e, target.t + step));
                if (target.t - step >= 0) options.add(placeOn(e, target.t - step));
            }
            if (!options.isEmpty()) return options.get(random.nextInt(options.size()));
        }
        Place far = null;
        double best = -1;
        for (int e = 0; e < edges.size(); e++) {
            int[] edge = edges.get(e);
            double at = field.length[edge[0]];
            if (edge[2] < 0 || Double.isInfinite(field.cost[edge[0]]) || at > max || at <= best) continue;
            best = at;
            far = placeOn(e, 0);
        }
        return far;
    }

    private Place placeOn(int e, double t) {
        int[] edge = edges.get(e);
        double[] p = nodes.get(edge[0]), q = nodes.get(edge[1]);
        return new Place(e, t, p[0] + t * (q[0] - p[0]), p[1] + t * (q[1] - p[1]), 0,
            edge[2] < 0 ? "" : streets.get(edge[2]).name);
    }

    // ---------------------------------------------------------------- geometria

    static double project(double x, double y, double ax, double ay, double bx, double by) {
        double dx = bx - ax, dy = by - ay, len = dx * dx + dy * dy;
        return len == 0 ? 0 : Math.max(0, Math.min(1, ((x - ax) * dx + (y - ay) * dy) / len));
    }

    private static int cell(double v) { return (int) Math.floor(v / CELL); }

    private static long key(int cx, int cy) { return ((long) cx << 32) ^ (cy & 0xffffffffL); }

    /** Celdas que toca un tramo, con una de margen. */
    private static Set<Long> cellsOf(double ax, double ay, double bx, double by) {
        Set<Long> out = new HashSet<>();
        int steps = (int) (Math.hypot(bx - ax, by - ay) / (CELL / 4.0)) + 1;
        for (int i = 0; i <= steps; i++) {
            int cx = cell(ax + (bx - ax) * i / steps), cy = cell(ay + (by - ay) * i / steps);
            for (int dx = -1; dx <= 1; dx++) for (int dy = -1; dy <= 1; dy++) out.add(key(cx + dx, cy + dy));
        }
        return out;
    }
}
