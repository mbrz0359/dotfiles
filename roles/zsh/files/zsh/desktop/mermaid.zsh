# mmdc (Mermaid CLI) renders diagrams in a browser through Puppeteer. Use Fedora's Firefox RPM:
# Puppeteer cannot start a Flatpak browser.
export PUPPETEER_BROWSER=firefox
export PUPPETEER_EXECUTABLE_PATH=/usr/bin/firefox
