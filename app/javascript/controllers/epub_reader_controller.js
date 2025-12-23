import { Controller } from "@hotwired/stimulus"

// EPUB Reader Controller - Updated version
export default class extends Controller {
  static values = {
    url: String,
    bookId: Number,
    sessionId: Number,
    initialCfi: String,
    cachedLocations: String
  }

  static targets = ["viewer", "progressBar", "progressText"]

  connect() {
    this.currentFontSize = 20 // Start with 20px
    this.initializeReader()
  }

  disconnect() {
    // Clean up event listeners
    if (this.keyHandler) {
      document.removeEventListener("keydown", this.keyHandler)
    }
    if (this.touchStartHandler) {
      this.viewerTarget.removeEventListener("touchstart", this.touchStartHandler)
    }
    if (this.touchEndHandler) {
      this.viewerTarget.removeEventListener("touchend", this.touchEndHandler)
    }

    // Destroy the rendition and book to free memory
    if (this.rendition) {
      this.rendition.destroy()
    }
    if (this.book) {
      this.book.destroy()
    }
  }

  async initializeReader() {
    try {
      // Wait for ePub to be available (loaded from CDN)
      if (typeof window.ePub === 'undefined') {
        console.error("ePub.js not loaded from CDN")
        this.showError("EPUB-Bibliothek konnte nicht geladen werden", "Die JavaScript-Bibliothek wurde nicht korrekt geladen. Bitte laden Sie die Seite neu.")
        return
      }

      // Show loading state
      this.showLoading("Lade Buch...")

      // Fetch the EPUB file as ArrayBuffer
      const response = await fetch(this.urlValue)
      if (!response.ok) {
        throw new Error(`HTTP ${response.status}: ${response.statusText}`)
      }

      const arrayBuffer = await response.arrayBuffer()

      this.showLoading("Bereite Buch vor...")

      // Initialize ePub.js with ArrayBuffer
      this.book = window.ePub(arrayBuffer)

      // Wait for book to be ready
      await this.book.ready

      // Load cached locations or generate new ones
      if (this.cachedLocationsValue && this.cachedLocationsValue !== "") {
        // Load cached locations - much faster!
        console.log("Loading cached locations...")
        this.book.locations.load(this.cachedLocationsValue)
        console.log("Cached locations loaded:", this.book.locations.total)
      } else {
        // Generate locations (slow, but only happens once)
        console.log("Generating locations (this takes a moment)...")
        await this.book.locations.generate(1024)
        console.log("Locations generated:", this.book.locations.total)

        // Save to database for next time
        await this.saveLocationsToDatabase()
      }

      // Clear loading message before rendering
      this.viewerTarget.innerHTML = ''

      // Create rendition AFTER locations are generated
      this.rendition = this.book.renderTo(this.viewerTarget, {
        width: "100%",
        height: "100%",
        spread: "none",
        flow: "scrolled", // Continuous scroll like a web page
        manager: "continuous",
        allowScriptedContent: false // Disable scripts for security
      })

      // Suppress font loading errors
      this.rendition.hooks.content.register((contents) => {
        contents.document.fonts.ready.catch(() => {
          // Ignore font loading errors
          console.warn("Some fonts could not be loaded, using fallback fonts")
        })
      })

      // Setup event listeners BEFORE display so relocated event is captured
      this.setupEventListeners()

      // Setup touch gestures for mobile
      this.setupGestures()

      // Apply beautiful typography overrides
      this.applyTypography()

      // Set initial font size
      this.rendition.themes.fontSize(`${this.currentFontSize}px`)

      // Load to initial position or start
      if (this.initialCfiValue && this.initialCfiValue !== "") {
        await this.rendition.display(this.initialCfiValue)
      } else {
        await this.rendition.display()
      }

      // Update page display after first render
      setTimeout(() => {
        this.updatePageDisplay()
      }, 500)
    } catch (error) {
      console.error("Failed to initialize EPUB reader:", error)
      console.error("Book URL:", this.urlValue)
      console.error("Initial CFI:", this.initialCfiValue)
      this.showError("Fehler beim Laden des Buches", error.message)
    }
  }

  showLoading(message = "Lade Buch...") {
    this.viewerTarget.innerHTML = `
      <div class="flex items-center justify-center h-full bg-gray-50">
        <div class="text-center">
          <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto mb-4"></div>
          <p class="text-gray-600 font-medium">${message}</p>
        </div>
      </div>
    `
  }

  showError(title, message) {
    this.viewerTarget.innerHTML = `
      <div class="flex items-center justify-center h-full bg-gray-50 p-8">
        <div class="max-w-md bg-white rounded-lg shadow-lg p-6 border-l-4 border-red-500">
          <div class="flex items-start">
            <div class="flex-shrink-0">
              <svg class="h-6 w-6 text-red-500" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z" />
              </svg>
            </div>
            <div class="ml-3">
              <h3 class="text-lg font-semibold text-gray-900 mb-2">${title}</h3>
              <p class="text-sm text-gray-600 mb-4">${message}</p>
              <a href="/books" class="inline-flex items-center px-4 py-2 bg-blue-500 hover:bg-blue-600 text-white rounded transition">
                ← Zurück zur Bibliothek
              </a>
            </div>
          </div>
        </div>
      </div>
    `
  }

  setupEventListeners() {
    // Track location changes
    this.rendition.on("relocated", (location) => {
      try {
        if (location && location.start) {
          // Calculate percentage from location
          let percentage = 0

          if (location.start.percentage !== undefined) {
            percentage = location.start.percentage
          } else if (location.start.location !== undefined && this.book.locations.total) {
            // Fallback: calculate from location index
            percentage = location.start.location / this.book.locations.total
          }

          console.log("Progress:", Math.round(percentage * 100) + "%", location.start)
          this.saveProgress(location.start.cfi, percentage)
        }
      } catch (error) {
        console.error("Error in relocated handler:", error)
      }
    })

    // Handle rendering errors
    this.rendition.on("rendered", () => {
      console.log("Page rendered successfully")
    })

    // Handle display errors
    this.rendition.on("displayError", (error) => {
      console.error("Display error:", error)
      this.showError("Anzeige-Fehler", "Ein Fehler ist beim Anzeigen dieser Seite aufgetreten. Versuchen Sie eine andere Seite.")
    })

    // Keyboard navigation
    this.keyHandler = (e) => {
      if (e.key === "ArrowLeft") {
        e.preventDefault()
        this.prevPage()
      }
      if (e.key === "ArrowRight") {
        e.preventDefault()
        this.nextPage()
      }
    }
    document.addEventListener("keydown", this.keyHandler)
  }

  setupGestures() {
    // Touch gestures for mobile
    let startX = 0
    let startY = 0

    this.touchStartHandler = (e) => {
      startX = e.touches[0].clientX
      startY = e.touches[0].clientY
    }

    this.touchEndHandler = (e) => {
      const endX = e.changedTouches[0].clientX
      const endY = e.changedTouches[0].clientY
      const diffX = startX - endX
      const diffY = startY - endY

      // Only trigger page turn if horizontal swipe is dominant
      if (Math.abs(diffX) > Math.abs(diffY) && Math.abs(diffX) > 50) {
        if (diffX > 0) {
          this.nextPage()
        } else {
          this.prevPage()
        }
      }
    }

    this.viewerTarget.addEventListener("touchstart", this.touchStartHandler)
    this.viewerTarget.addEventListener("touchend", this.touchEndHandler)
  }

  applyTypography() {
    // Apply beautiful, readable typography inspired by 37signals
    this.rendition.themes.default({
      "body": {
        "font-family": "-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif !important",
        "line-height": "1.7 !important",
        "color": "#1a1a1a",
        "padding": "2rem 1.5rem !important",
        "text-align": "left !important"
      },
      "p": {
        "margin": "0 0 1.25em 0 !important",
        "line-height": "1.7 !important"
      },
      "h1, h2, h3, h4, h5, h6": {
        "font-weight": "700 !important",
        "line-height": "1.3 !important",
        "margin-top": "1.5em !important",
        "margin-bottom": "0.75em !important"
      },
      "h1": {
        "font-size": "2.25em !important",
        "margin-top": "0 !important"
      },
      "h2": {
        "font-size": "1.75em !important"
      },
      "h3": {
        "font-size": "1.5em !important"
      },
      "li": {
        "margin-bottom": "0.5em !important"
      },
      "*": {
        "max-width": "100% !important"
      }
    })

    // Center content with comfortable reading width
    this.rendition.hooks.content.register((contents) => {
      const style = contents.document.createElement('style')
      style.textContent = `
        body {
          max-width: 42em !important;
          margin: 0 auto !important;
          padding: 2rem 1.5rem !important;
        }
      `
      contents.document.head.appendChild(style)
    })
  }

  nextPage() {
    if (this.rendition) {
      try {
        this.rendition.next()
      } catch (error) {
        console.error("Error navigating to next page:", error)
      }
    }
  }

  prevPage() {
    if (this.rendition) {
      try {
        this.rendition.prev()
      } catch (error) {
        console.error("Error navigating to previous page:", error)
      }
    }
  }

  async saveProgress(cfi, percentage) {
    const csrfToken = document.querySelector("[name='csrf-token']").content

    try {
      await fetch(`/reading_sessions/${this.sessionIdValue}`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body: JSON.stringify({
          reading_session: {
            cfi_location: cfi,
            progress_percentage: Math.round(percentage * 100),
            last_read_at: new Date().toISOString()
          }
        })
      })

      // Update progress bar and text
      const progressPercent = Math.round(percentage * 100)
      if (this.hasProgressBarTarget) {
        this.progressBarTarget.style.width = `${progressPercent}%`
      }
      if (this.hasProgressTextTarget) {
        this.progressTextTarget.textContent = `${progressPercent}%`
      }
    } catch (error) {
      console.error("Failed to save progress:", error)
    }
  }

  async saveLocationsToDatabase() {
    const csrfToken = document.querySelector("[name='csrf-token']").content
    const locationsJson = this.book.locations.save()

    try {
      await fetch(`/books/${this.bookIdValue}/cache_locations`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body: JSON.stringify({
          locations_json: locationsJson
        })
      })
      console.log("Locations cached in database for faster loading next time")
    } catch (error) {
      console.error("Failed to cache locations:", error)
    }
  }

  updatePageDisplay() {
    try {
      const location = this.rendition.currentLocation()
      if (location && location.start && location.start.displayed) {
        if (this.hasCurrentPageTarget && this.hasTotalPagesTarget) {
          this.currentPageTarget.textContent = location.start.displayed.page
          this.totalPagesTarget.textContent = location.start.displayed.total
        }
      }
    } catch (error) {
      console.error("Failed to update page display:", error)
    }
  }

  increaseFontSize() {
    if (this.rendition) {
      this.currentFontSize = Math.min(this.currentFontSize + 2, 32) // Max 32px
      this.rendition.themes.fontSize(`${this.currentFontSize}px`)
    }
  }

  decreaseFontSize() {
    if (this.rendition) {
      this.currentFontSize = Math.max(this.currentFontSize - 2, 14) // Min 14px
      this.rendition.themes.fontSize(`${this.currentFontSize}px`)
    }
  }

  toggleTheme() {
    if (!this.rendition) return

    // Toggle between light and dark theme
    if (!this.isDarkTheme) {
      // Dark mode - high contrast white on dark
      this.rendition.themes.override("color", "#ffffff")
      this.rendition.themes.override("background", "#2a2a2a")
      this.isDarkTheme = true
    } else {
      // Light mode - dark on white
      this.rendition.themes.override("color", "#1a1a1a")
      this.rendition.themes.override("background", "#ffffff")
      this.isDarkTheme = false
    }
  }

  async addBookmark() {
    const location = this.rendition.currentLocation()
    if (!location || !location.start) return

    const csrfToken = document.querySelector("[name='csrf-token']").content

    try {
      const response = await fetch("/bookmarks", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body: JSON.stringify({
          bookmark: {
            book_id: this.bookIdValue,
            cfi_location: location.start.cfi
          }
        })
      })

      if (response.ok) {
        // Show success feedback
        console.log("Lesezeichen gesetzt!")
      }
    } catch (error) {
      console.error("Failed to add bookmark:", error)
    }
  }

  async jumpToBeginning() {
    if (this.rendition) {
      await this.rendition.display(0)
      console.log("Zum Anfang gesprungen")
    }
  }

  async markAsRead() {
    const csrfToken = document.querySelector("[name='csrf-token']").content

    try {
      await fetch(`/reading_sessions/${this.sessionIdValue}`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body: JSON.stringify({
          reading_session: {
            completed: true,
            completed_at: new Date().toISOString(),
            progress_percentage: 100
          }
        })
      })

      console.log("Als gelesen markiert!")
      // Redirect to library after short delay
      setTimeout(() => {
        window.location.href = "/books"
      }, 500)
    } catch (error) {
      console.error("Failed to mark as read:", error)
    }
  }

  async resetProgress() {
    if (!confirm("Fortschritt wirklich zurücksetzen? Diese Aktion kann nicht rückgängig gemacht werden.")) {
      return
    }

    const csrfToken = document.querySelector("[name='csrf-token']").content

    try {
      await fetch(`/reading_sessions/${this.sessionIdValue}`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body: JSON.stringify({
          reading_session: {
            cfi_location: "",
            progress_percentage: 0,
            completed: false,
            completed_at: null
          }
        })
      })

      console.log("Fortschritt zurückgesetzt!")
      // Reload page to reset
      window.location.reload()
    } catch (error) {
      console.error("Failed to reset progress:", error)
    }
  }
}
