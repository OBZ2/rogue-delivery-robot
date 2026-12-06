import Foundation

/// Every tunable number. Mirrors prototype/config.py. Pass a modified copy to
/// `World(config:seed:)` to tune the game or to isolate behavior in tests.
public struct Config {
    // Grid
    public var gridWidth = 30
    public var gridHeight = 20

    // Robot (seconds per tile step)
    public var robotStart = Point(4, 4)
    public var robotStepRoad = 0.09
    public var robotStepWalk = 0.14       // sidewalk / park
    public var robotStepDamaged = 0.30
    public var robotStepFence = 0.25      // time spent breaking a fence
    public var robotStunSeconds = 0.5
    public var robotStunGrace = 1.0

    // Goal
    public var goalMinDistance = 10

    // Traffic
    public var carCount = 14
    public var carCountHot = 28
    public var carMax = 60
    public var carStepSeconds = 0.28
    public var carPatience = 2.0
    public var carRetrySeconds = 5.0
    public var carSpawnInterval = 3.0
    public var carSpawnIntervalHot = 1.0
    public var carSpawnMinRobotDistance = 5
    public var roadDebrisChance = 0.3

    // Heat
    public var heatMax = 100.0
    public var heatPerDamage = 10.0
    public var heatCleanDelivery = -15.0
    public var heatDecayDelay = 5.0
    public var heatDecayPerSecond = 1.0
    public var heatWarnThreshold = 40.0
    public var heatHotThreshold = 70.0

    // Run end
    public var runSeconds = 180.0
    public var heatCaughtSeconds = 8.0

    // Score
    public var scoreBase = 100.0
    public var scoreTimePenalty = 3.0
    public var scoreMinBase = 10.0
    public var scoreCleanBonus = 50.0
    public var scoreHeatBonus = 1.0

    public init() {}
}
