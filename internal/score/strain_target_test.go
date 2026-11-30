package score_test

import (
	"encoding/json"
	"reflect"
	"testing"

	"github.com/dhruvkelawala/ghoops/internal/score"
)

func TestStrainTargetGoldenVectorsAndVersion(t *testing.T) {
	var file struct {
		Version string `json:"score_version"`
		Cases   []struct {
			Name  string
			Input struct {
				Recovery   score.Recovery `json:"recovery"`
				Value      *float64       `json:"strain_value"`
				Confidence *string        `json:"strain_confidence"`
				Intent     string         `json:"intent"`
				Load       score.Load     `json:"load"`
			}
			Expected score.StrainTarget
		}
	}
	vectorFile(t, "strain_target", &file)
	if file.Version != score.Version {
		t.Fatalf("score version %q, vector %q", score.Version, file.Version)
	}
	for _, tc := range file.Cases {
		t.Run(tc.Name, func(t *testing.T) {
			strain := score.Strain{Rating: score.Rating{Value: tc.Input.Value}, Confidence: tc.Input.Confidence}
			got := score.StrainTargetFor(tc.Input.Recovery, strain, tc.Input.Intent, tc.Input.Load)
			if !reflect.DeepEqual(got, tc.Expected) {
				actual, _ := json.Marshal(got)
				expected, _ := json.Marshal(tc.Expected)
				t.Fatalf("target = %s, want %s", actual, expected)
			}
		})
	}
}
