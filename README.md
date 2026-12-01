# OpenPhotos

Open-source, local-first cross-platform photo manager for **Android**, **Windows**, and **Linux** built with **Tauri v2**.

## Included Features
- **44 Custom 24×24 SVG Icons** (People/Contacts, Code `<>`, Selection Actions, Settings, Devices, Navigation)
- **Live Theme & UI Customizer** (Warm Espresso Dark, Warm Light, custom accent/background, fonts, font size, button size, corner radius, scroll speed — saved on device)
- **Photos, Collections, Create & Search Tabs** (Memories + Video Memories, glide multi-select with 10-action sheet, Year/Month/Date/Format sorting, Magnifier, PIN/Pattern Locked Folder, Smart People/Documents/Code & Auto-Categories)
- **Non-Destructive Edit Modes, EXIF Metadata, Lens OCR & Multi-Provider AI Agent** (Google AI Studio, Anthropic, OpenAI, OpenRouter, Ollama)

## Push to GitHub & Auto-Compile (.apk, .exe, .AppImage/.deb)

1. Unzip this folder and push it to a new GitHub repository:
   ```bash
   git init
   git add .
   git commit -m "Initial OpenPhotos release"
   git branch -M main
   git remote add origin https://github.com/<your-username>/openphotos.git
   git push -u origin main
   ```
2. In GitHub, open **Settings → Actions → General → Workflow permissions**, choose **Read and write permissions**, and click **Save**.
3. Push a version tag to trigger the automated Android, Windows, and Linux builds:
   ```bash
   git tag v0.1.0
   git push origin v0.1.0
   ```
   Your `.apk`, `.exe`, `.msi`, `.AppImage`, and `.deb` installers will appear automatically under **Releases**.
