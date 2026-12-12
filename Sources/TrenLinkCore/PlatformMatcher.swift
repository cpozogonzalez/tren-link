import Foundation

public enum PlatformMatchResult: Sendable, Equatable {
    case confirmed(
        trainLine: String,
        trainNumber: String,
        destination: String,
        platform: Int,
        arrivalSeconds: Int
    )
    case wrongTrainTrackChange(
        incomingLine: String,
        incomingDestination: String,
        incomingPlatform: Int,
        expectedLine: String,
        expectedDestination: String,
        newPlatform: Int?,
        reason: String
    )
    case wrongTrain(
        incomingLine: String,
        incomingDestination: String,
        incomingPlatform: Int,
        expectedLine: String,
        expectedDestination: String
    )
    case informational(
        incomingLine: String,
        incomingDestination: String,
        platform: Int,
        arrivalSeconds: Int
    )
}

public enum PlatformMatcher {
    public static func evaluate(
        expected: Departure?,
        beacon: PlatformBeaconPayload
    ) -> PlatformMatchResult {
        guard let expected else {
            return .informational(
                incomingLine: beacon.incomingLineCode,
                incomingDestination: beacon.incomingDestination,
                platform: beacon.platform,
                arrivalSeconds: beacon.arrivalSeconds
            )
        }

        let sameTrainNumber = !expected.trainNumber.isEmpty &&
            expected.trainNumber == beacon.incomingTrainNumber
        let sameLineAndDest = expected.lineCode.caseInsensitiveCompare(beacon.incomingLineCode) == .orderedSame &&
            expected.destination.caseInsensitiveCompare(beacon.incomingDestination) == .orderedSame

        if sameTrainNumber || sameLineAndDest {
            return .confirmed(
                trainLine: beacon.incomingLineCode,
                trainNumber: beacon.incomingTrainNumber,
                destination: beacon.incomingDestination,
                platform: beacon.platform,
                arrivalSeconds: beacon.arrivalSeconds
            )
        }

        if let redirectPlatform = beacon.expectedTrainRedirectPlatform {
            let reason = beacon.reassignedReason ?? "Last-minute platform reassignment at station"
            return .wrongTrainTrackChange(
                incomingLine: beacon.incomingLineCode,
                incomingDestination: beacon.incomingDestination,
                incomingPlatform: beacon.platform,
                expectedLine: expected.lineCode,
                expectedDestination: expected.destination,
                newPlatform: redirectPlatform,
                reason: reason
            )
        }

        return .wrongTrain(
            incomingLine: beacon.incomingLineCode,
            incomingDestination: beacon.incomingDestination,
            incomingPlatform: beacon.platform,
            expectedLine: expected.lineCode,
            expectedDestination: expected.destination
        )
    }
}
