package lx.taxidriver;

import java.util.List;
import zombie.characters.IsoPlayer;
import zombie.core.properties.PropertyContainer;
import zombie.iso.IsoCell;
import zombie.iso.IsoGridSquare;
import zombie.iso.IsoObject;
import zombie.iso.IsoWorld;
import zombie.iso.SpriteDetails.IsoFlagType;
import zombie.iso.SpriteDetails.IsoObjectType;
import zombie.iso.objects.IsoThumpable;
import zombie.pathfind.VehiclePoly;
import zombie.vehicles.BaseVehicle;

/**
 * Lo que frena a un auto, leido de la partida. Sigue las reglas de IsoChunk.calcPhysics, que es de donde el
 * juego saca los choques: si alla no hay cuerpo (arbustos, vallas con CarSlowFactor), aca tampoco.
 */
final class World implements Obstacles.Terrain {
    /** El taxi mismo, que no es obstaculo. */
    BaseVehicle self;

    @Override public int at(int x, int y) {
        IsoCell cell = IsoWorld.instance.currentCell;
        IsoGridSquare square = cell.getGridSquare(x, y, 0);
        if (square == null) return Obstacles.UNLOADED;
        return code(square);
    }

    private static int code(IsoGridSquare square) {
        PropertyContainer props = square.getProperties();
        if (props.has(IsoFlagType.water) || !props.has(IsoFlagType.solidfloor)) return Obstacles.SOLID;
        int code = 0;
        for (int i = 0; i < square.getObjects().size(); i++) {
            IsoObject object = (IsoObject) square.getObjects().get(i);
            if (object.sprite == null || object.sprite.name == null) continue;
            String name = object.sprite.name;
            boolean column = name.contains("lighting_outdoor_") || name.equals("recreational_sports_01_21")
                || name.equals("recreational_sports_01_19") || name.equals("recreational_sports_01_32");
            if (column && !(object.getProperties().has("MoveType")
                    && "WallObject".equals(object.getProperties().get("MoveType")))) {
                code |= Obstacles.POLE;
                break;
            }
        }
        if (square.has(IsoObjectType.isMoveAbleObject)) code |= Obstacles.POLE;
        if (square.has(IsoObjectType.tree)) {
            String tree = props.get("tree");
            boolean sapling = "1".equals(tree) || "2".equals(tree) && "2".equals(props.get("WindType"));
            if (!sapling) code |= Obstacles.POLE;
        } else if (props.has(IsoFlagType.solid) || props.has(IsoFlagType.solidtrans) || props.has(IsoFlagType.blocksight)
                || square.HasStairs() || blockedByPlayer(square)) {
            return Obstacles.SOLID;
        }
        if (props.has("CarSlowFactor")) return code;
        boolean open = props.has(IsoFlagType.open);
        if (props.has(IsoFlagType.collideW) || props.has(IsoFlagType.windowW)
                || props.has(IsoFlagType.DoorWallW) && props.has(IsoFlagType.doorW) && !open) code |= Obstacles.WALL_W;
        if (props.has(IsoFlagType.collideN) || props.has(IsoFlagType.windowN)
                || props.has(IsoFlagType.DoorWallN) && props.has(IsoFlagType.doorN) && !open) code |= Obstacles.WALL_N;
        String shape = props.has("PhysicsShape") ? props.get("PhysicsShape") : null;
        if (shape != null) {
            switch (shape) {
                case "Solid" -> code |= Obstacles.SOLID;
                case "Tree" -> code |= Obstacles.POLE;
                case "WallN" -> code |= Obstacles.WALL_N;
                case "WallW" -> code |= Obstacles.WALL_W;
                case "WallS" -> code |= Obstacles.WALL_S;
                case "WallE" -> code |= Obstacles.WALL_E;
                default -> { }
            }
        }
        if (props.has("PhysicsMesh")) code |= Obstacles.SOLID;
        return code;
    }

    private static boolean blockedByPlayer(IsoGridSquare square) {
        for (IsoObject object : square.getSpecialObjects()) {
            if (object instanceof IsoThumpable thumpable && thumpable.isBlockAllTheSquare()) return true;
        }
        return false;
    }

    @Override public void boxes(List<Obstacles.Box> out) {
        for (BaseVehicle vehicle : IsoWorld.instance.currentCell.getVehicles()) {
            if (vehicle == self || vehicle.getScript() == null) continue;
            if (self != null && (vehicle == self.getVehicleTowing() || far(vehicle.getX(), vehicle.getY()))) continue;
            VehiclePoly p = vehicle.getPoly();
            double ax = p.x2 - p.x1, ay = p.y2 - p.y1, bx = p.x3 - p.x2, by = p.y3 - p.y2;
            double a = Math.hypot(ax, ay), b = Math.hypot(bx, by);
            if (a < 1e-3 || b < 1e-3) continue;
            double cx = (p.x1 + p.x2 + p.x3 + p.x4) / 4, cy = (p.y1 + p.y2 + p.y3 + p.y4) / 4;
            out.add(a >= b ? new Obstacles.Box(cx, cy, ax / a, ay / a, a / 2, b / 2)
                : new Obstacles.Box(cx, cy, bx / b, by / b, b / 2, a / 2));
        }
        for (IsoPlayer player : IsoPlayer.players) {
            if (player == null || player.isDead() || player.getVehicle() != null || player.getZ() >= 1) continue;
            out.add(new Obstacles.Box(player.getX(), player.getY(), 1, 0, 0.7, 0.7));
        }
    }

    private boolean far(double x, double y) {
        return Math.abs(x - self.getX()) > 90 || Math.abs(y - self.getY()) > 90;
    }
}
