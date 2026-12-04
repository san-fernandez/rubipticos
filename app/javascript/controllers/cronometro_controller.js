import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["reloj"]
  static values = { inicio: Number }

  connect() {
    this.tick()
    this.timer = setInterval(() => this.tick(), 1000)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  tick() {
    const segundos = Math.max(0, Math.floor(Date.now() / 1000) - this.inicioValue)
    this.relojTarget.textContent = this.formatear(segundos)
  }

  formatear(segundos) {
    const horas = Math.floor(segundos / 3600)
    const minutos = Math.floor((segundos % 3600) / 60)
    const resto = String(segundos % 60).padStart(2, "0")

    if (horas === 0) return `${minutos}:${resto}`
    return `${horas}:${String(minutos).padStart(2, "0")}:${resto}`
  }
}
