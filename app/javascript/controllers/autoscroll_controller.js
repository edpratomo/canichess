import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="autoscroll"
// Usage: <div data-controller="autoscroll" data-autoscroll-delay-value="5000" data-autoscroll-scroll-duration-value="3000" style="overflow-y: auto; max-height: 80vh;">
export default class extends Controller {
  static values = {
    delay: { type: Number, default: 3000 },
    scrollDuration: { type: Number, default: 2000 }
  }

  connect() {
    this.scrolling = true
    this.loop()
  }

  disconnect() {
    this.scrolling = false
    clearTimeout(this.timer)
  }

  async loop() {
    while (this.scrolling) {
      await this.smoothScroll(this.element.scrollHeight)
      await this.wait()
      if (!this.scrolling) break

      await this.smoothScroll(0)
      await this.wait()
    }
  }

  smoothScroll(targetTop) {
    return new Promise((resolve) => {
      const startTop = this.element.scrollTop
      const distance = targetTop - startTop
      const startTime = Date.now()
      const duration = this.scrollDurationValue

      const animate = () => {
        const elapsed = Date.now() - startTime
        const progress = Math.min(elapsed / duration, 1)

        this.element.scrollTop = startTop + distance * progress

        if (progress < 1) {
          requestAnimationFrame(animate)
        } else {
          resolve()
        }
      }

      requestAnimationFrame(animate)
    })
  }

  wait() {
    return new Promise((resolve) => {
      this.timer = setTimeout(resolve, this.delayValue)
    })
  }
}
