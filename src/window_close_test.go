package main

import (
	"testing"

	"github.com/wailsapp/wails/v3/pkg/application"
	"github.com/wailsapp/wails/v3/pkg/events"
)

type fakeWindow struct {
	hooks      map[events.WindowEventType]func(*application.WindowEvent)
	listeners  map[events.WindowEventType]func(*application.WindowEvent)
	fullscreen bool
	hidden     int
}

func newFakeWindow() *fakeWindow {
	return &fakeWindow{
		hooks:     map[events.WindowEventType]func(*application.WindowEvent){},
		listeners: map[events.WindowEventType]func(*application.WindowEvent){},
	}
}

func (w *fakeWindow) RegisterHook(event events.WindowEventType, callback func(*application.WindowEvent)) func() {
	w.hooks[event] = callback
	return func() {}
}

func (w *fakeWindow) OnWindowEvent(event events.WindowEventType, callback func(*application.WindowEvent)) func() {
	w.listeners[event] = callback
	return func() {}
}

func (w *fakeWindow) Hide() application.Window {
	w.hidden++
	return nil
}

func (w *fakeWindow) IsFullscreen() bool { return w.fullscreen }

func (w *fakeWindow) UnFullscreen() { w.fullscreen = false }

func (w *fakeWindow) close(t *testing.T) {
	t.Helper()
	hook := w.hooks[events.Common.WindowClosing]
	if hook == nil {
		t.Fatal("no closing hook registered")
	}
	event := application.NewWindowEvent()
	hook(event)
	if !event.IsCancelled() {
		t.Fatal("closing was not cancelled, so the window would be destroyed")
	}
}

func (w *fakeWindow) exitFullscreen() {
	if listener := w.listeners[events.Mac.WindowDidExitFullScreen]; listener != nil {
		listener(application.NewWindowEvent())
	}
}

func TestHideOnCloseKeepsWindowForDockReopen(t *testing.T) {
	window := newFakeWindow()
	hideOnClose(window)
	window.close(t)
	if window.hidden != 1 {
		t.Fatalf("hidden %d times, want 1", window.hidden)
	}
}

func TestHideOnCloseLeavesFullscreenBeforeHiding(t *testing.T) {
	window := newFakeWindow()
	window.fullscreen = true
	hideOnClose(window)
	window.close(t)
	if window.fullscreen || window.hidden != 0 {
		t.Fatalf("fullscreen=%v hidden=%d, want to leave fullscreen before hiding", window.fullscreen, window.hidden)
	}
	window.exitFullscreen()
	window.exitFullscreen()
	if window.hidden != 1 {
		t.Fatalf("hidden %d times, want 1", window.hidden)
	}
}
