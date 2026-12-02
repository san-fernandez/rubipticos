import { Controller } from "@hotwired/stimulus"

// Reloj de la partida. Es solo visual: el tiempo oficial lo calcula el servidor
// (finished_at - started_at) y el navegador nunca manda tiempos.
//
// Cuenta desde started_at (guardado en la base), no desde que se abrió la página:
// al recargar o volver a la partida muestra el tiempo real transcurrido.
//
// Connects to data-controller="cronometro"
export default class extends Controller {
  static targets = ["reloj"]
  static values = { inicio: Number } // started_at en segundos Unix

  connect() {
    this.tick()
    this.timer = setInterval(() => this.tick(), 1000)
  }

  // Turbo saca el elemento de la página: frenamos el intervalo para que no siga en memoria.
  disconnect() {
    clearInterval(this.timer)
  }

  tick() {
    const segundos = Math.max(0, Math.floor(Date.now() / 1000) - this.inicioValue)
    this.relojTarget.textContent = this.formatear(segundos)
  }

  // 247 => "4:07"; desde la primera hora, 3847 => "1:04:07".
  formatear(segundos) {
    const horas = Math.floor(segundos / 3600)
    const minutos = Math.floor((segundos % 3600) / 60)
    const resto = String(segundos % 60).padStart(2, "0")

    if (horas === 0) return `${minutos}:${resto}`
    return `${horas}:${String(minutos).padStart(2, "0")}:${resto}`
  }
}
