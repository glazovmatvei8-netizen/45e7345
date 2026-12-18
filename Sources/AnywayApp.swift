import SwiftUI
import WebKit
import AVFoundation
import UserNotifications

@main
struct AnywayApp: App {
    @State private var isSplashFinished = false
    @State private var showModMenu = false
    @State private var isAtChatList = true

    @State private var userAvatarURL: String = ""
    @State private var userNickname: String = "Мой профиль"

    @AppStorage("mod_custom_theme") private var customTheme = true
    @AppStorage("mod_liquid_glass") private var liquidGlass = true
    @AppStorage("mod_glass_sound") private var glassSound = true
    @AppStorage("mod_anti_delete") private var antiDelete = true
    @AppStorage("mod_dock_enabled") private var dockEnabled = true

    @AppStorage("grad_color_1") private var gradHex1 = "#0D1B3E"
    @AppStorage("grad_color_2") private var gradHex2 = "#3A0CA3"
    @AppStorage("grad_color_3") private var gradHex3 = "#590D22"

    @StateObject private var webBridge = WebBridgeController()

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .bottom) {
                if customTheme {
                    LinearGradient(
                        colors: [Color(hex: gradHex1), Color(hex: gradHex2), Color(hex: gradHex3)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .ignoresSafeArea()
                } else {
                    Color(red: 6/255, green: 5/255, blue: 15/255)
                        .ignoresSafeArea()
                }

                WebView(
                    url: URL(string: "https://anywaychat.ru")!,
                    bridge: webBridge,
                    customTheme: $customTheme,
                    liquidGlass: $liquidGlass,
                    glassSound: $glassSound,
                    antiDelete: $antiDelete,
                    dockEnabled: $dockEnabled,
                    gradHex1: $gradHex1,
                    gradHex2: $gradHex2,
                    gradHex3: $gradHex3,
                    isAtChatList: $isAtChatList,
                    userAvatarURL: $userAvatarURL,
                    userNickname: $userNickname,
                    onOpenMods: {
                        haptic(.medium)
                        showModMenu = true
                    }
                )
                .opacity(isSplashFinished ? 1 : 0)

                if isSplashFinished && dockEnabled && isAtChatList {
                    LiquidGlassDock(
                        liquidGlass: liquidGlass,
                        avatarURL: userAvatarURL,
                        nickname: userNickname,
                        onProfileTap: {
                            haptic(.light)
                            webBridge.triggerAction("openProfile")
                        },
                        onModsTap: {
                            haptic(.medium)
                            showModMenu = true
                        },
                        onSettingsTap: {
                            haptic(.light)
                            webBridge.triggerAction("openSettings")
                        }
                    )
                    .padding(.horizontal, 18)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if !isSplashFinished {
                    SplashVideoView {
                        withAnimation(.easeOut(duration: 0.35)) {
                            isSplashFinished = true
                        }
                    }
                    .ignoresSafeArea()
                }
            }
            .preferredColorScheme(.dark)
            .sheet(isPresented: $showModMenu) {
                ModMenuView(
                    customTheme: $customTheme,
                    liquidGlass: $liquidGlass,
                    glassSound: $glassSound,
                    antiDelete: $antiDelete,
                    dockEnabled: $dockEnabled,
                    gradHex1: $gradHex1,
                    gradHex2: $gradHex2,
                    gradHex3: $gradHex3
                )
            }
            .onAppear {
                requestNotifications()
            }
        }
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private func requestNotifications() {
        let center = UNUserNotificationCenter.current()
        center.delegate = NotificationDelegate.shared
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }
}

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .badge])
    }
}

final class WebBridgeController: ObservableObject {
    weak var webView: WKWebView?

    func triggerAction(_ action: String) {
        let js = "window.__anywayNativeAction && window.__anywayNativeAction('\(action)');"
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }
}
struct LiquidGlassDock: View {
    let liquidGlass: Bool
    let avatarURL: String
    let nickname: String
    var onProfileTap: () -> Void
    var onModsTap: () -> Void
    var onSettingsTap: () -> Void

    private var initialLetter: String {
        let trimmed = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "Мой профиль" { return "A" }
        return String(trimmed.prefix(1)).uppercased()
    }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onProfileTap) {
                HStack(spacing: 10) {
                    if let url = URL(string: avatarURL), !avatarURL.isEmpty {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            default:
                                letterAvatar
                            }
                        }
                        .frame(width: 36, height: 36)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 0.8))
                    } else {
                        letterAvatar
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text(nickname.isEmpty ? "Мой профиль" : nickname)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text("Мой профиль")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.65))
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: onModsTap) {
                HStack(spacing: 5) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .bold))
                    Text("Mods")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.14))
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(Color.white.opacity(0.25), lineWidth: 0.7)
                )
            }
            .buttonStyle(.plain)

            Button(action: onSettingsTap) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.white.opacity(0.9))
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Circle())
                    .overlay(
                        Circle().stroke(Color.white.opacity(0.2), lineWidth: 0.7)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Group {
                if liquidGlass {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.18), Color.white.opacity(0.03)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        )
                } else {
                    Capsule()
                        .fill(Color(red: 22/255, green: 20/255, blue: 34/255).opacity(0.95))
                }
            }
        )
        .overlay(
            Capsule()
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(liquidGlass ? 0.45 : 0.15), Color.white.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(0.45), radius: 16, x: 0, y: 8)
    }

    private var letterAvatar: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.45, green: 0.22, blue: 0.85), Color(red: 0.85, green: 0.2, blue: 0.45)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 36, height: 36)
            Text(initialLetter)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
        .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 0.8))
    }
}

struct ModMenuView: View {
    @Binding var customTheme: Bool
    @Binding var liquidGlass: Bool
    @Binding var glassSound: Bool
    @Binding var antiDelete: Bool
    @Binding var dockEnabled: Bool
    @Binding var gradHex1: String
    @Binding var gradHex2: String
    @Binding var gradHex3: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Liquid Glass & Стиль")) {
                    Toggle("Liquid Glass (преломление)", isOn: $liquidGlass)
                        .onChange(of: liquidGlass) { _ in haptic() }

                    if liquidGlass {
                        Toggle("Звук капель воды при нажатии", isOn: $glassSound)
                            .onChange(of: glassSound) { _ in haptic() }
                    }

                    Toggle("Стеклянный островок снизу", isOn: $dockEnabled)
                        .onChange(of: dockEnabled) { _ in haptic() }

                    Toggle("Кастомный градиент фона", isOn: $customTheme)
                        .onChange(of: customTheme) { _ in haptic() }

                    if customTheme {
                        ColorPicker("Цвет 1 (верх)", selection: Binding(
                            get: { Color(hex: gradHex1) },
                            set: { gradHex1 = $0.toHex() }
                        ))
                        ColorPicker("Цвет 2 (середина)", selection: Binding(
                            get: { Color(hex: gradHex2) },
                            set: { gradHex2 = $0.toHex() }
                        ))
                        ColorPicker("Цвет 3 (низ)", selection: Binding(
                            get: { Color(hex: gradHex3) },
                            set: { gradHex3 = $0.toHex() }
                        ))

                        Button("Сбросить цвета по умолчанию") {
                            haptic()
                            gradHex1 = "#0D1B3E"
                            gradHex2 = "#3A0CA3"
                            gradHex3 = "#590D22"
                        }
                        .foregroundColor(.pink)
                    }
                }

                Section(header: Text("Функции чата")) {
                    Toggle("Сохранять удаленные сообщения", isOn: $antiDelete)
                        .onChange(of: antiDelete) { _ in haptic() }
                }
            }
            .navigationTitle("Anyway Mods")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        haptic()
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func haptic() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

struct SplashVideoView: UIViewRepresentable {
    var onFinished: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = PlayerContainerView()
        view.backgroundColor = UIColor(red: 6/255, green: 5/255, blue: 15/255, alpha: 1)

        if let url = Bundle.main.url(forResource: "splash", withExtension: "mp4") {
            let player = AVPlayer(url: url)
            player.isMuted = true
            view.playerLayer.player = player
            view.playerLayer.videoGravity = .resizeAspect

            NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: player.currentItem,
                queue: .main
            ) { _ in
                onFinished()
            }
            player.play()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                onFinished()
            }
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    final class PlayerContainerView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
struct WebView: UIViewRepresentable {
    let url: URL
    @ObservedObject var bridge: WebBridgeController
    @Binding var customTheme: Bool
    @Binding var liquidGlass: Bool
    @Binding var glassSound: Bool
    @Binding var antiDelete: Bool
    @Binding var dockEnabled: Bool
    @Binding var gradHex1: String
    @Binding var gradHex2: String
    @Binding var gradHex3: String
    @Binding var isAtChatList: Bool
    @Binding var userAvatarURL: String
    @Binding var userNickname: String
    var onOpenMods: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onOpenMods: onOpenMods,
            isAtChatList: $isAtChatList,
            userAvatarURL: $userAvatarURL,
            userNickname: $userNickname
        )
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let wsHookJS = """
        (function() {
            const OrigWS = window.WebSocket;
            const seenMsgIds = new Set();

            window.WebSocket = function(url, protocols) {
                const ws = protocols ? new OrigWS(url, protocols) : new OrigWS(url);
                ws.addEventListener('message', function(event) {
                    try {
                        if (typeof event.data !== 'string' || !event.data.startsWith('{')) return;
                        const payload = JSON.parse(event.data);
                        const msg = payload.message || payload.data || payload;

                        if (msg && typeof msg === 'object') {
                            const text = msg.text || msg.content || msg.body;
                            const id = msg.id || msg._id || msg.messageId;
                            const isNewEvent = (payload.type || payload.event || '').toLowerCase().includes('message') ||
                                               (payload.type || payload.event || '').toLowerCase().includes('new');

                            if (text && typeof text === 'string' && text.trim().length > 0 && isNewEvent) {
                                if (id && seenMsgIds.has(id)) return;
                                if (id) seenMsgIds.add(id);

                                const myNick = window.__anywayMyNick || '';
                                const sender = msg.senderName || msg.username || msg.author?.username || msg.sender?.username || 'Новое сообщение';
                                if (myNick && sender === myNick) return;

                                window.webkit.messageHandlers.anywayBridge.postMessage({
                                    type: 'notify',
                                    title: sender,
                                    body: text.trim()
                                });
                            }
                        }
                    } catch (e) {}
                });
                return ws;
            };
            window.WebSocket.prototype = OrigWS.prototype;
        })();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: wsHookJS, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )

        if let cachedLG = UserDefaults.standard.string(forKey: "cached_millkivey_lg_js"), !cachedLG.isEmpty {
            config.userContentController.addUserScript(
                WKUserScript(source: cachedLG, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
            )
        }

        let disableZoomJS = """
        (function() {
            var meta = document.querySelector('meta[name=viewport]');
            if (!meta) {
                meta = document.createElement('meta');
                meta.name = 'viewport';
                document.head.appendChild(meta);
            }
            meta.setAttribute('content', 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no');
            document.addEventListener('gesturestart', function(e) { e.preventDefault(); }, { passive: false });
        })();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: disableZoomJS, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )
        let coreScriptsJS = """
        (function() {
            function bindLogo() {
                const candidates = document.querySelectorAll('img[src*="mark"], header img, a[href="/"], [class*="logo"], [class*="brand"]');
                candidates.forEach(el => {
                    if (!el.dataset.modBound) {
                        el.dataset.modBound = '1';
                        el.style.cursor = 'pointer';
                        el.addEventListener('click', function(e) {
                            e.preventDefault();
                            e.stopPropagation();
                            window.webkit.messageHandlers.anywayBridge.postMessage({ type: 'openMods' });
                        }, true);
                    }
                });
            }

            document.addEventListener('touchstart', function(e) {
                if (e.target.closest('button, [role="button"]')) {
                    window.webkit.messageHandlers.anywayBridge.postMessage({ type: 'hapticLight' });
                }
            }, { passive: true });

            function getNativeBottomBar() {
                const profileEl = Array.from(document.querySelectorAll('*')).find(
                    el => el.children.length === 0 && el.textContent && el.textContent.trim() === 'Мой профиль'
                );
                if (!profileEl) return null;
                let parent = profileEl.parentElement;
                for (let i = 0; i < 5 && parent; i++) {
                    const r = parent.getBoundingClientRect();
                    if (r.width > window.innerWidth * 0.75 && r.height >= 44 && r.height <= 115) {
                        return parent;
                    }
                    parent = parent.parentElement;
                }
                return profileEl.parentElement;
            }

            window.__anywayNativeAction = function(action) {
                const bar = getNativeBottomBar();
                if (!bar) return;

                if (action === 'openProfile') {
                    const profileText = Array.from(bar.querySelectorAll('*')).find(
                        el => el.textContent && el.textContent.includes('Мой профиль')
                    );
                    if (profileText) {
                        (profileText.closest('button, a, [role="button"]') || bar.firstElementChild || profileText).click();
                    }
                } else if (action === 'openSettings') {
                    const buttons = Array.from(bar.querySelectorAll('button, a, [role="button"]'));
                    if (buttons.length > 0) {
                        buttons.sort((a, b) => b.getBoundingClientRect().left - a.getBoundingClientRect().left);
                        buttons[0].click();
                    } else {
                        const svgs = Array.from(bar.querySelectorAll('svg'));
                        if (svgs.length > 0) {
                            svgs.sort((a, b) => b.getBoundingClientRect().left - a.getBoundingClientRect().left);
                            svgs[0].dispatchEvent(new MouseEvent('click', { bubbles: true }));
                        }
                    }
                }
            };

            function extractAvatar(bar) {
                const imgs = Array.from(bar.querySelectorAll('img'));
                for (const img of imgs) {
                    if (img.src && !img.src.includes('mark-')) {
                        return img.src;
                    }
                }
                const allEls = Array.from(bar.querySelectorAll('*'));
                for (const el of allEls) {
                    const bg = window.getComputedStyle(el).backgroundImage;
                    if (bg && bg.startsWith('url(')) {
                        const match = bg.match(/url\\(["']?(.*?)["']?\\)/);
                        if (match && match[1]) return match[1];
                    }
                }
                return '';
            }

            function checkScreenAndProfile() {
                const bar = getNativeBottomBar();

                const topLeftButtons = Array.from(document.querySelectorAll('button, a, [role="button"]')).filter(btn => {
                    const r = btn.getBoundingClientRect();
                    return r.width > 10 && r.width < 80 && r.height > 10 && r.height < 80 && r.left >= 0 && r.left < 65 && r.top >= 0 && r.top < 110;
                });
                const hasBackButton = topLeftButtons.some(btn => btn.querySelector('svg') !== null);

                const allInputs = Array.from(document.querySelectorAll('input, textarea, [contenteditable="true"]'));
                const hasChatInput = allInputs.some(el => {
                    const r = el.getBoundingClientRect();
                    const ph = (el.getAttribute('placeholder') || '').toLowerCase();
                    return r.width > 100 && r.height > 18 && r.top > window.innerHeight * 0.5 && !ph.includes('поиск');
                });

                let isChatListVisible = false;
                if (bar && !hasBackButton && !hasChatInput) {
                    const r = bar.getBoundingClientRect();
                    if (r.width > 150 && r.left >= -10 && r.right <= window.innerWidth + 10 && r.bottom > window.innerHeight - 130) {
                        isChatListVisible = true;
                    }
                }

                if (bar) {
                    const avatarSrc = extractAvatar(bar);
                    const lines = bar.innerText.split('\\n').map(s => s.trim()).filter(s => s && s !== 'Мой профиль');
                    const nick = lines.length > 0 ? lines[0] : '';
                    if (nick) window.__anywayMyNick = nick;

                    window.webkit.messageHandlers.anywayBridge.postMessage({
                        type: 'profileData',
                        avatar: avatarSrc,
                        nickname: nick
                    });
                }

                window.webkit.messageHandlers.anywayBridge.postMessage({
                    type: 'screenState',
                    isChatList: isChatListVisible
                });
            }

            setInterval(() => {
                bindLogo();
                checkScreenAndProfile();
            }, 400);
        })();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: coreScriptsJS, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )

        if let modURL = Bundle.main.url(forResource: "mod", withExtension: "js"),
           let modSource = try? String(contentsOf: modURL, encoding: .utf8) {
            config.userContentController.addUserScript(
                WKUserScript(source: modSource, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
            )
        }

        let notifyJS = """
        window.Notification = function(title, options) {
            window.webkit.messageHandlers.anywayBridge.postMessage({
                type: 'notify',
                title: title || 'Anyway',
                body: (options && options.body) ? options.body : ''
            });
        };
        window.Notification.permission = 'granted';
        window.Notification.requestPermission = function(cb) { if (cb) cb('granted'); return Promise.resolve('granted'); };
        """
        config.userContentController.addUserScript(
            WKUserScript(source: notifyJS, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )

        config.userContentController.add(context.coordinator, name: "anywayBridge")

        let web = WKWebView(frame: .zero, configuration: config)
        context.coordinator.webView = web
        bridge.webView = web
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.bounces = false

        if let lgURL = URL(string: "https://githubusercontent.com") {
            URLSession.shared.dataTask(with: lgURL) { data, _, _ in
                if let data = data, let scriptText = String(data: data, encoding: .utf8), scriptText.contains("LiquidGlass") {
                    UserDefaults.standard.set(scriptText, forKey: "cached_millkivey_lg_js")
                    DispatchQueue.main.async {
                        web.evaluateJavaScript(scriptText + "\nif (window.LiquidGlass && window.LiquidGlass.auto) { window.LiquidGlass.auto(); }", completionHandler: nil)
                    }
                }
            }.resume()
        }

        web.load(URLRequest(url: url))
        return web
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {
        let styleJS = """
        (function() {
            let bgCanvas = document.getElementById('anyway-wallpaper');
            if (!bgCanvas) {
                bgCanvas = document.createElement('canvas');
                bgCanvas.id = 'anyway-wallpaper';
                bgCanvas.width = 512;
                bgCanvas.height = 1024;
                bgCanvas.style.cssText = 'position:fixed;inset:0;width:100vw;height:100vh;z-index:-10;pointer-events:none;';
                document.body.prepend(bgCanvas);
            }

            if (\(customTheme)) {
                const ctx = bgCanvas.getContext('2d');
                const grad = ctx.createLinearGradient(0, 0, 512, 1024);
                grad.addColorStop(0, '\(gradHex1)');
                grad.addColorStop(0.5, '\(gradHex2)');
                grad.addColorStop(1, '\(gradHex3)');
                ctx.fillStyle = grad;
                ctx.fillRect(0, 0, 512, 1024);
                bgCanvas.style.display = 'block';
                document.body.setAttribute('data-glass-source', '#anyway-wallpaper');
            } else {
                bgCanvas.style.display = 'none';
                document.body.removeAttribute('data-glass-source');
            }

            let st = document.getElementById('anyway-dynamic-mods');
            if (!st) {
                st = document.createElement('style');
                st.id = 'anyway-dynamic-mods';
                document.head.appendChild(st);
            }

            let css = '';
            if (\(customTheme)) {
                css += `html, body, #root, main, [class*="app"], [class*="layout"], [class*="sidebar"], [class*="chat-list"] { background: transparent !important; background-color: transparent !important; }`;
            }

            if (\(liquidGlass)) {
                css += `
                    header, [class*="header"], [class*="search"], [class*="banner"], [class*="reply"], [class*="modal"], [class*="card"] {
                        --glass-bezel: 26;
                        --glass-depth: 32;
                        --glass-blur: 4;
                        --glass-ior: 1.5;
                        --glass-rainbow: 1.4;
                        --glass-shine: 0.35;
                    }
                `;
            }
            st.textContent = css;

            const glassPanels = document.querySelectorAll('header, [class*="header"], [class*="search"], [class*="banner"], [class*="reply"], [class*="modal"], [class*="card"]');
            glassPanels.forEach(el => {
                if (\(liquidGlass)) {
                    if (!el.hasAttribute('data-glass')) el.setAttribute('data-glass', 'panel');
                } else {
                    el.removeAttribute('data-glass');
                }
            });

            if (window.LiquidGlass) {
                window.LiquidGlass.config.sound = (\(liquidGlass) && \(glassSound)) ? 0.5 : 0;
                if (\(liquidGlass) && window.LiquidGlass.auto) {
                    window.LiquidGlass.auto();
                }
            }

            const allBottomCandidates = Array.from(document.querySelectorAll('div, footer, nav'));
            allBottomCandidates.forEach(el => {
                if (el.innerText && el.innerText.includes('Мой профиль') && el.getBoundingClientRect().bottom > window.innerHeight - 100 && el.getBoundingClientRect().height < 110) {
                    el.style.opacity = \(dockEnabled) ? '0' : '1';
                    el.style.pointerEvents = \(dockEnabled) ? 'none' : 'auto';
                }
            });
        })();
        """
        uiView.evaluateJavaScript(styleJS, completionHandler: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var onOpenMods: () -> Void
        @Binding var isAtChatList: Bool
        @Binding var userAvatarURL: String
        @Binding var userNickname: String
        weak var webView: WKWebView?

        init(onOpenMods: @escaping () -> Void,
             isAtChatList: Binding<Bool>,
             userAvatarURL: Binding<String>,
             userNickname: Binding<String>) {
            self.onOpenMods = onOpenMods
            self._isAtChatList = isAtChatList
            self._userAvatarURL = userAvatarURL
            self._userNickname = userNickname
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "anywayBridge",
                  let dict = message.body as? [String: Any],
                  let type = dict["type"] as? String else { return }

            switch type {
            case "openMods":
                DispatchQueue.main.async {
                    self.onOpenMods()
                }
            case "screenState":
                if let isList = dict["isChatList"] as? Bool {
                    DispatchQueue.main.async {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            self.isAtChatList = isList
                        }
                    }
                }
            case "profileData":
                let avatar = (dict["avatar"] as? String) ?? ""
                let nick = (dict["nickname"] as? String) ?? ""
                DispatchQueue.main.async {
                    if !avatar.isEmpty { self.userAvatarURL = avatar }
                    if !nick.isEmpty { self.userNickname = nick }
                }
            case "hapticLight":
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            case "notify":
                let content = UNMutableNotificationContent()
                content.title = (dict["title"] as? String) ?? "Anyway"
                content.body = (dict["body"] as? String) ?? ""
                content.sound = .default
                let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
                UNUserNotificationCenter.current().add(request)
            default:
                break
            }
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if navigationAction.navigationType == .linkActivated,
               let url = navigationAction.request.url,
               let scheme = url.scheme, scheme == "http" || scheme == "https",
               let host = url.host?.lowercased(), !host.hasSuffix("anywaychat.ru") {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
            }
            return nil
        }

        @available(iOS 15.0, *)
        func webView(_ webView: WKWebView,
                     requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                     initiatedByFrame frame: WKFrameInfo,
                     type: WKMediaCaptureType,
                     decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(origin.host.hasSuffix("anywaychat.ru") ? .grant : .prompt)
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (13, 27, 62)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: 1)
    }

    func toHex() -> String {
        let uic = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uic.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}
