/// Nouveau volume après un geste, avec un plafond optionnel.
/// Le plafond empêche de monter au-delà, sans baisser un volume déjà plus fort.
public func limitedVolume(current: Float, delta: Float, ceiling: Float?) -> Float {
    let upper = delta > 0 ? max(ceiling ?? 1, current) : 1
    return min(max(current + delta, 0), min(upper, 1))
}
