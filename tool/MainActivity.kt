package br.julio1021.carteira

import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build
import android.webkit.WebView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

/** Copiado para android/ por tool/preparar_android.sh. */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "carteira/aparelho").setMethodCallHandler { pedido, resposta ->
            if (pedido.method == "dados") resposta.success(dados()) else resposta.notImplemented()
        }
    }

    /** Cada dado é independente: se um falhar, os outros vão assim mesmo. */
    private fun dados(): Map<String, String> {
        val r = HashMap<String, String>()
        r["pacote"] = packageName
        r["android"] = Build.VERSION.RELEASE
        r["aparelho"] = "${Build.MANUFACTURER} ${Build.MODEL}"
        fun junta(nome: String, valor: () -> String?) {
            try {
                valor()?.let { r[nome] = it }
            } catch (_: Exception) {
            }
        }
        junta("sha1") { sha1() }
        junta("versao") { packageManager.getPackageInfo(packageName, 0).let { "${it.versionName} (${codigo(it)})" } }
        junta("servicos") { packageManager.getPackageInfo("com.google.android.gms", 0).versionName }
        junta("loja") { packageManager.getPackageInfo("com.android.vending", 0).versionName }
        junta("webview") { if (Build.VERSION.SDK_INT >= 26) WebView.getCurrentWebViewPackage()?.let { "${it.packageName} ${it.versionName}" } else null }
        return r
    }

    @Suppress("DEPRECATION")
    private fun codigo(p: PackageInfo): Long = if (Build.VERSION.SDK_INT >= 28) p.longVersionCode else p.versionCode.toLong()

    /** A assinatura do app instalado, no formato que o Google Cloud pede. */
    @Suppress("DEPRECATION")
    private fun sha1(): String? {
        val assinaturas = if (Build.VERSION.SDK_INT >= 28) {
            packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES).signingInfo?.apkContentsSigners
        } else {
            packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES).signatures
        }
        val bytes = assinaturas?.firstOrNull()?.toByteArray() ?: return null
        return MessageDigest.getInstance("SHA-1").digest(bytes).joinToString(":") { "%02X".format(it) }
    }
}
