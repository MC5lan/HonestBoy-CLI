//go:build ignore

// Usage: go run scripts/gen-million.go <dir> [count]
// Generates empty files for the E2 million-file drill. Not part of the build.
package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"sync"
	"sync/atomic"
	"time"
)

func main() {
	if len(os.Args) < 2 || len(os.Args) > 3 {
		fmt.Fprintln(os.Stderr, "usage: go run scripts/gen-million.go <dir> [count]")
		os.Exit(2)
	}
	dir := os.Args[1]
	count := 1000000
	if len(os.Args) == 3 {
		n, err := strconv.Atoi(os.Args[2])
		if err != nil || n <= 0 {
			fmt.Fprintln(os.Stderr, "count must be a positive integer")
			os.Exit(2)
		}
		count = n
	}
	if err := os.MkdirAll(dir, 0o755); err != nil {
		panic(err)
	}

	start := time.Now()
	jobs := make(chan int, 1024)
	var wg sync.WaitGroup
	var done atomic.Int64
	for w := 0; w < 8; w++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			for i := range jobs {
				name := filepath.Join(dir, fmt.Sprintf("f%07d", i))
				f, err := os.OpenFile(name, os.O_CREATE|os.O_WRONLY, 0o644)
				if err != nil {
					panic(err)
				}
				_ = f.Close()
				if n := done.Add(1); n%100000 == 0 {
					fmt.Printf("created %d in %s\n", n, time.Since(start).Round(time.Second))
				}
			}
		}()
	}
	for i := 0; i < count; i++ {
		jobs <- i
	}
	close(jobs)
	wg.Wait()
	fmt.Printf("created %d empty files in %s\n", count, time.Since(start).Round(time.Millisecond))
}
