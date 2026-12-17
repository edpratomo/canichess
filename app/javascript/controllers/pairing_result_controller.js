import { Controller } from "@hotwired/stimulus"
import consumer from "../channels/consumer"

// Connects to data-controller="pairing-result"
export default class extends Controller {
  static values = { round: String }

  connect() {
    this.subscription = consumer.subscriptions.create("PairingResultChannel", {
      received: data => this.update(data)
    })
  }

  disconnect() {
    this.subscription?.unsubscribe()
  }

  update({ round, results }) {
    if (this.hasRoundValue && round !== this.roundValue) return

    for (const [bo, result] of Object.entries(results || {})) {
      const cell = document.getElementById(`pairing_result_${bo}`)
      if (cell) cell.textContent = result
    }
  }
}
