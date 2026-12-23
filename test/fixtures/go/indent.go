// Every line is already where gofmt puts it. Lines continued after an operator
// and raw strings are left out: `=` is known to get those wrong.

package main

import (
	"fmt"
	"strings"
)

var y = map[string][]int{
	"b": {
		3,
	},
}

type T struct {
	In struct {
		V int
	}
}

func (t *T) Do(
	a int,
) error {
	switch a {
	case 1:
		fmt.Println("one")
	default:
		if a > 2 {
			// comment
			return nil
		} else {
			fmt.Println("x")
		}
	}

	select {
	case v := <-ch:
		fmt.Println(v)
	}

	s := strings.NewReplacer(
		"a", "b",
	).Replace(b)

	for _, tt := range ts {
		run(tt.Name, func(n string) {
			fmt.Println(n)
		})
	}
	return nil
}
