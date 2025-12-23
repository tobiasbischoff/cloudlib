import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["menu"]

  toggle(event) {
    event.stopPropagation()
    if (this.menuTarget.style.display === "none") {
      this.menuTarget.style.display = "block"
    } else {
      this.menuTarget.style.display = "none"
    }
  }

  close() {
    this.menuTarget.style.display = "none"
  }

  // Close when clicking outside
  connect() {
    this.outsideClickHandler = (e) => {
      if (!this.element.contains(e.target)) {
        this.close()
      }
    }
    document.addEventListener("click", this.outsideClickHandler)
  }

  disconnect() {
    document.removeEventListener("click", this.outsideClickHandler)
  }
}
