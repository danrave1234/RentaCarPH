"""Run with Python Playwright and Chrome. Pass the showcase base URL."""
import sys
from playwright.sync_api import sync_playwright


with sync_playwright() as playwright:
    browser = playwright.chromium.launch(channel="chrome")
    for width, height in [(764, 429), (360, 800), (1280, 720)]:
        page = browser.new_page(viewport={"width": width, "height": height})
        page.goto(sys.argv[1])
        page.evaluate("document.fonts.ready")
        page.keyboard.press("Tab")
        assert page.locator(".skip-link:focus").count() == 1
        page.keyboard.press("Enter")
        page.wait_for_selector("main:focus")
        # Wait for smooth fragment navigation to finish before measuring.
        page.evaluate("""async () => {
            let stable = 0, last = scrollY;
            while (stable < 6) {
                await new Promise(requestAnimationFrame);
                stable = last === scrollY ? stable + 1 : 0;
                last = scrollY;
            }
        }""")
        header = page.locator("header").bounding_box()
        title = page.locator("h1").bounding_box()
        bottom = header["y"] + header["height"]
        print(width, height, "header bottom", bottom, "heading top", title["y"])
        assert bottom <= title["y"] and title["y"] + title["height"] <= height
        page.keyboard.press("Tab")
        assert page.locator("main a:focus").count() == 1
        page.close()
    browser.close()
