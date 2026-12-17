import SwiftUI
import WebKit
import AVFoundation
import UserNotifications

@main
struct AnywayApp: App {
    @State private var isSplashFinished = false
    @State private var showModMenu = false
    @AppStorage("mod_custom_theme") private var customTheme = false
    @AppStorage("mod_anti_delete") private var antiDelete = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(red: 6/255, green: 5/255, blue: 15/255).ignoresSafeArea()

                WebView(
                    url: URL(string: "https://anywaychat.ru")!,
                    customTheme: $customTheme,
                    antiDelete: $antiDelete,
                    onOpenMods: {
                        let generator = UIImpactFeedbackGenerator(style: .medium)
                        generator.impactOccurred()
                        showModMenu = true
                    }
                )
                .opacity(isSplashFinished ? 1 : 0)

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
                ModMenuView(customTheme: $customTheme, antiDelete: $antiDelete)
            }
            .onAppear {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
            }
        }
    }
}

struct ModMenuView: View {
    @Binding var customTheme: Bool
    @Binding var antiDelete: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Внешний вид"), footer: Text("Изменения применятся сразу после закрытия меню.")) {
                    Toggle("Сине-бордовый градиент", isOn: $customTheme)
                        .onChange(of: customTheme) { _ in haptic() }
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
    @Binding var customTheme: Bool
    @Binding var antiDelete: Bool
    var onOpenMods: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onOpenMods: onOpenMods)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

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

        let hookUIJS = """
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

            setInterval(bindLogo, 1500);
            bindLogo();
        })();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: hookUIJS, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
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
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.bounces = false

        web.load(URLRequest(url: url))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        let themeJS = customTheme ? """
        (function() {
            let st = document.getElementById('anyway-custom-theme');
            if (!st) {
                st = document.createElement('style');
                st.id = 'anyway-custom-theme';
                document.head.appendChild(st);
            }
            st.textContent = `
                body, #root, main {
                    background: linear-gradient(135deg, #0d1b3e 0%, #3a0ca3 45%, #590d22 100%) !important;
                }
            `;
        })();
        """ : """
        (function() {
            let st = document.getElementById('anyway-custom-theme');
            if (st) st.remove();
        })();
        """
        uiView.evaluateJavaScript(themeJS, completionHandler: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var onOpenMods: () -> Void
        weak var webView: WKWebView?

        init(onOpenMods: @escaping () -> Void) {
            self.onOpenMods = onOpenMods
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
