package score

type StrainTarget struct {
	Low          *float64 `json:"low"`
	High         *float64 `json:"high"`
	Intent       string   `json:"intent"`
	Position     *string  `json:"position"`
	Status       string   `json:"status"`
	Reason       *string  `json:"reason"`
	Basis        string   `json:"basis"`
	ChronicTrimp *float64 `json:"chronic_trimp"`
	AcuteTrimp   *float64 `json:"acute_trimp"`
}

func StrainTargetFor(recovery Recovery, strain Strain, intent string, load Load) StrainTarget {
	target := StrainTarget{Intent: intent, Status: recovery.Status, Reason: recovery.Reason, Basis: "recovery"}
	useLoad := load.LoadsCounted >= StrainLoadMinLoads
	if useLoad {
		target.Basis = "load"
	}
	if load.LoadsCounted > 0 {
		target.ChronicTrimp = ptr(round(load.ChronicTrimp, 1))
		target.AcuteTrimp = ptr(round(load.AcuteTrimp, 1))
	}
	if recovery.Value != nil {
		offset := 0.0
		switch intent {
		case "restore":
			offset = StrainTargetRestoreOffset
		case "overreach":
			offset = StrainTargetOverreachOffset
		}
		centre := StrainTargetBase + StrainTargetPerRecovery*(*recovery.Value)
		if useLoad {
			const neutralRecovery = 50
			recoveryFraction := (*recovery.Value - neutralRecovery) / neutralRecovery
			fatigue := max(0, load.AcuteTrimp-load.ChronicTrimp)
			centreTrimp := max(0, load.ChronicTrimp*(1+StrainLoadRecoveryGain*recoveryFraction)-StrainLoadFatigueGain*fatigue)
			centre = TrimpToStrain(centreTrimp)
		}
		centre += offset
		target.Low = ptr(round(clamp(centre-StrainTargetHalfWidth, 0, 21), 1))
		target.High = ptr(round(clamp(centre+StrainTargetHalfWidth, 0, 21), 1))
		target.Status, target.Reason = "ok", nil
	}
	if strain.Confidence != nil && *strain.Confidence == "low" {
		target.Reason = ptr("low_coverage")
		return target
	}
	if target.Low != nil && strain.Value != nil {
		position := "within"
		if *strain.Value < *target.Low {
			position = "below"
		} else if *strain.Value > *target.High {
			position = "above"
		}
		target.Position = &position
	}
	return target
}
