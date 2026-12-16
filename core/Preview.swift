/// Reasons a valid exchange cannot be promised yet. Only the forecast
/// reads this value, so input, hashes and replay order are unchanged.
public enum Disruption: Equatable {
    case exterior, scheduled, stopEnding, pendingInput
}

extension State {
    public func previewRisk(replacing: Move?, pendingInput: Bool) -> Disruption? {
        let horizon = tuning.confirmTicks + tuning.animTicks
        if stage.duration - tick < horizon { return .stopEnding }
        if phase + 1 < stage.timeline.count && stage.timeline[phase + 1].at - tick <= horizon {
            return .exterior
        }
        // Include overdue changes still waiting for a blocking swap.
        if cursor < stage.events.count && stage.events[cursor].at - tick <= horizon {
            return .scheduled
        }
        if pendingInput || undoPending || !intents.isEmpty || swaps.contains(where: { $0.move != replacing })
        {
            return .pendingInput
        }
        return nil
    }
}
