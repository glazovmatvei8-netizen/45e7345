import SwiftUI
import WebKit
import AVFoundation
import UserNotifications

@main
struct AnywayApp: App {
    @State private var isSplashFinished = false

    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(red: 6/255, green: 5/255, blue: 15/255).ignoresSafeArea()

                WebView(url: URL(string: "https://anywaychat.ru")!)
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
            .onAppear {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
            }
        }
    }
}

// Плеер для видео-заставки splash.mp4
struct SplashVideoView: UIViewRepresentable {
    var onFinished: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = PlayerContainerView()
        view.backgroundColor = UIColor(red: 6/255, green: 5/255, blue: 15/255, alpha: 1)

        if let url = Bundle.main.url(forResource: "splash", withExtension: "mp4") {
            let player = AVPlayer(url: url)
            player.isMuted = true
            view.playerLayer.player = player
            // .resizeAspect — видео целиком по центру; .resizeAspectFill — растянуть на весь экран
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

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        // 1. Скрипт жесткого запрета зума (щипком и при фокусе на поле ввода)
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
            document.addEventListener('gesturechange', function(e) { e.preventDefault(); }, { passive: false });
            document.addEventListener('gestureend', function(e) { e.preventDefault(); }, { passive: false });
        })();
        """
        let zoomScript = WKUserScript(source: disableZoomJS, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        config.userContentController.addUserScript(zoomScript)

        // 2. Перехват веб-уведомлений, пока приложение открыто
        let notifyJS = """
        window.Notification = function(title, options) {
            window.webkit.messageHandlers.localNotify.postMessage({
                title: title || 'Anyway',
                body: (options && options.body) ? options.body : ''
            });
        };
        window.Notification.permission = 'granted';
        window.Notification.requestPermission = function(cb) {
            if (cb) cb('granted');
            return Promise.resolve('granted');
        };
        """
        let notifyScript = WKUserScript(source: notifyJS, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        config.userContentController.addUserScript(notifyScript)
        config.userContentController.add(context.coordinator, name: "localNotify")

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.bounces = false // Убираем резиновый отскок страницы

        web.load(URLRequest(url: url))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        // Показ локального уведомления iOS при срабатывании JS Notification
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "localNotify",
                  let dict = message.body as? [String: String] else { return }
            let content = UNMutableNotificationContent()
            content.title = dict["title"] ?? "Anyway"
            content.body = dict["body"] ?? ""
            content.sound = .default
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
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
