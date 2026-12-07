import { Controller } from "@hotwired/stimulus"
import consumer from "../channels/consumer"

// Connects to data-controller="tpr"
export default class extends Controller {
  connect() {
    console.log("TPR controller connected");
    this.subscription = consumer.subscriptions.create("TprChannel", {
      received: data => {
        // Update DOM
        console.log("stimulus received TPR:", data);
        if (data.tpr >= 1800) {
          $('#tpr_' + data.standing_no).html('<span class="text-warning">' + data.tpr + '</span>');
        } else {
          $('#tpr_' + data.standing_no).html(data.tpr);
        }
      }
    })
  }

  disconnect() {
    if (this.subscription) {
      consumer.subscriptions.remove(this.subscription)
    }
  }
}
