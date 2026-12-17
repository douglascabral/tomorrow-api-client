package main

import (
	"sync/atomic"

	"github.com/wailsapp/wails/v3/pkg/application"
	"github.com/wailsapp/wails/v3/pkg/events"
)

type hideableWindow interface {
	RegisterHook(events.WindowEventType, func(*application.WindowEvent)) func()
	OnWindowEvent(events.WindowEventType, func(*application.WindowEvent)) func()
	Hide() application.Window
	IsFullscreen() bool
	UnFullscreen()
}

// hideOnClose keeps a closed window alive so that Wails can show it again when
// the user clicks the macOS dock icon. Quitting the application is unaffected.
func hideOnClose(window hideableWindow) {
	var hideAfterFullscreen atomic.Bool
	window.RegisterHook(events.Common.WindowClosing, func(event *application.WindowEvent) {
		event.Cancel()
		// Hiding a fullscreen window leaves a black space behind, so leave
		// fullscreen first and hide once the transition ends.
		if window.IsFullscreen() {
			hideAfterFullscreen.Store(true)
			window.UnFullscreen()
			return
		}
		window.Hide()
	})
	window.OnWindowEvent(events.Mac.WindowDidExitFullScreen, func(*application.WindowEvent) {
		if hideAfterFullscreen.CompareAndSwap(true, false) {
			window.Hide()
		}
	})
}
