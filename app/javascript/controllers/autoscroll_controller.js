import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="autoscroll"
// Usage: <div data-controller="autoscroll" data-autoscroll-delay-value="5000" data-autoscroll-scroll-speed-value="300" style="overflow-y: auto; max-height: 80vh;">
export default class extends Controller {
  static values = {
    delay: { type: Number, default: 3000 },
    scrollSpeed: { type: Number, default: 300 }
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
      await this.wait()
      if (!this.scrolling) break

      await this.smoothScroll(this.element.scrollHeight - this.element.clientHeight)
      await this.wait()
      if (!this.scrolling) break

      await this.smoothScroll(0)
    }
  }

  smoothScroll(targetTop) {
    return new Promise((resolve) => {
      const startTop = this.element.scrollTop
      const distance = Math.abs(targetTop - startTop)
      const startTime = Date.now()
      const duration = (distance / this.scrollSpeedValue) * 1000

      console.log(`Scrolling from ${startTop} to ${targetTop} (distance: ${distance}px, speed: ${this.scrollSpeedValue}px/s, duration: ${duration.toFixed(0)}ms)`)

      const animate = () => {
        const elapsed = Date.now() - startTime
        const progress = Math.min(elapsed / duration, 1)

        this.element.scrollTop = startTop + (targetTop - startTop) * progress

        if (progress < 1) {
          requestAnimationFrame(animate)
        } else {
          console.log(`Scroll complete, took ${Date.now() - startTime}ms`)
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
