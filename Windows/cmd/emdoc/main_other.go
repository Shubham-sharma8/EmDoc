//go:build !windows

package main

import "fmt"

func main() {
	fmt.Println("EmDoc Windows binary target — build with GOOS=windows")
}
