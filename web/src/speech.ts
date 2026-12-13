// Spoken cues with the Web Speech API (Services/Speech.swift on the Mac). The voice choice is per device, so it lives
// outside the shared log; the on/off switch is the log's `voiceEnabled`.
import { settings } from './model/kettlebell'

const voiceKey = 'kettlebell-buddy/voice'
const synth = typeof speechSynthesis === 'undefined' ? undefined : speechSynthesis

export function englishVoices(): SpeechSynthesisVoice[] {
  const quality = (v: SpeechSynthesisVoice) => (/premium/i.test(v.name) ? 2 : /enhanced|natural|neural/i.test(v.name) ? 1 : 0)
  return (synth?.getVoices() ?? [])
    .filter((v) => v.lang.toLowerCase().startsWith('en'))
    .sort((a, b) => quality(b) - quality(a) || Number(b.lang === 'en-US') - Number(a.lang === 'en-US') || Number(b.localService) - Number(a.localService))
}

export const chosenVoice = () => localStorage.getItem(voiceKey) ?? ''

export function chooseVoice(uri: string) {
  if (uri) localStorage.setItem(voiceKey, uri)
  else localStorage.removeItem(voiceKey)
}

export function say(text: string, force = false) {
  if (!synth || (!force && !settings.voiceEnabled)) return
  synth.cancel()
  const u = new SpeechSynthesisUtterance(text)
  const voices = englishVoices()
  const voice = voices.find((v) => v.voiceURI === chosenVoice()) ?? voices[0]
  if (voice) {
    u.voice = voice
    u.lang = voice.lang
  }
  synth.speak(u)
}

export function stopSpeaking() {
  synth?.cancel()
}

export const canSpeak = () => !!synth

/** Voices load asynchronously in some browsers; call `fn` when the list changes. */
export function onVoices(fn: () => void) {
  synth?.addEventListener('voiceschanged', fn)
  return () => synth?.removeEventListener('voiceschanged', fn)
}
