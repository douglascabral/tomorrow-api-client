import { mount } from 'svelte';
import App from './App.svelte';
import './app.css';

// Keep touch keyboards and smart punctuation from rewriting URLs, headers and JSON.
document.addEventListener('focusin', ({ target }) => {
  if (!(target instanceof HTMLInputElement || target instanceof HTMLTextAreaElement)) return;
  target.setAttribute('autocapitalize', 'off');
  target.setAttribute('autocorrect', 'off');
  target.spellcheck = false;
});

mount(App, { target: document.getElementById('app')! });
