import com.android.build.api.artifact.SingleArtifact
import org.gradle.api.artifacts.component.ModuleComponentIdentifier
import java.util.Base64
import java.util.Properties
import javax.xml.parsers.DocumentBuilderFactory
import org.w3c.dom.Element

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.exactsize.exact_size"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.trinomiallabs.exactsize" // Product Owner 2026-12-05; namespace and Kotlin package unchanged
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 28 // ADR-001: Android 9 minimum (HEIC decode on all supported devices)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // FEAT-025 ads (FR-37, ADR-008): the ad network app ID per build type. Debug and profile use
    // Google's published sample app ID. Release reads `exactsize.adsAppId` from a -P property (CI
    // repository variable) or the git-ignored android/local.properties; never committed.
    // Without it, release keeps the sample ID and checkAdIds fails the build (FEAT-025-T10).
    val sampleAdsAppId = "ca-app-pub-3940256099942544~3347511713"
    val localProps = Properties().apply {
        rootProject.file("local.properties").takeIf { it.exists() }?.inputStream()?.use { load(it) }
    }
    val releaseAdsAppId = ((findProperty("exactsize.adsAppId") as String?) ?: localProps.getProperty("exactsize.adsAppId"))?.trim()
    buildTypes.configureEach { manifestPlaceholders["adsAppId"] = sampleAdsAppId }
    buildTypes.getByName("release") { manifestPlaceholders["adsAppId"] = releaseAdsAppId ?: sampleAdsAppId }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// FEAT-001 (ADR-006): photo picker and camera contracts, FileProvider. Versions from the
// gate G1 record (docs/features/FEAT-001-pick-image/t01/spike_record.md, item e).
dependencies {
    implementation("androidx.activity:activity:1.10.1")
    implementation("androidx.core:core:1.16.0")
}

// FEAT-001-T09 (FR-18, AC-6.4, ADR-006) and FEAT-007-T04 (FR-8, FR-18, NFR-5, ADR-007): fail the
// release build if the merged manifest asks for camera, media or broad storage permissions or an
// uncapped WRITE_EXTERNAL_STORAGE, exports a provider, widens or adds a FileProvider, or loses the
// IMAGE_CAPTURE query. It only reports; it never strips entries with tools:node="remove" except the
// FEAT-016 2.0 F3 named list.
// Each run also self-tests: broken copies of the real manifest must each be refused.
// FEAT-016-T02 (FR-8, FR-11, NFR-5): every requested permission must be on a reviewed allow-list,
// and a marker file proves to CI that the task ran (non-verbose `flutter build` hides its log line).
// The task is registered for the release variant by name; a product-flavor change must rename it
// per variant and update the CI marker assertion.
abstract class CheckMergedManifest : DefaultTask() {
    @get:InputFile abstract val manifest: RegularFileProperty
    @get:InputFile abstract val cameraPaths: RegularFileProperty
    @get:InputFile abstract val sharePaths: RegularFileProperty
    @get:InputFile abstract val backupRules: RegularFileProperty
    @get:InputFile abstract val sourceManifest: RegularFileProperty
    @get:Input abstract val applicationId: Property<String>
    @get:OutputFile abstract val marker: RegularFileProperty

    private val followFr12 = "Follow FEAT-016 FR-12 (docs/features/FEAT-016-on-device-privacy/claims.md)."

    private val android = "http://schemas.android.com/apk/res/android"
    private val tools = "http://schemas.android.com/tools"

    // FEAT-016 2.0 F2 (FEAT-025-T05): reviewed components and package-visibility queries, a note
    // each (FEAT-025-T01 V2). Any other provider, receiver, service or query fails the build.
    private val reviewedProviders = mapOf(
        "androidx.core.content.FileProvider" to "FEAT-001 camera FileProvider (rules below)",
        "com.exactsize.exact_size.ShareFileProvider" to "FEAT-007 share FileProvider (rules below)",
        "androidx.startup.InitializationProvider" to "AndroidX startup: lifecycle, profile installer, WorkManager init; no network",
        "com.google.android.gms.ads.MobileAdsInitProvider" to "FEAT-025: ad SDK reads its app ID at process start; no network (T01 V3)",
    )
    private val reviewedServices = mapOf(
        "com.google.android.gms.metadata.ModuleDependencies" to "FEAT-001: backported photo picker request, disabled",
        "com.google.android.gms.ads.AdService" to "FEAT-025: ad SDK service, not exported",
        "androidx.work.impl.background.systemalarm.SystemAlarmService" to "WorkManager (ad SDK), not exported",
        "androidx.work.impl.background.systemjob.SystemJobService" to "WorkManager (ad SDK), exported only to the system job scheduler",
        "androidx.work.impl.foreground.SystemForegroundService" to "WorkManager (ad SDK), not exported",
        "androidx.room.MultiInstanceInvalidationService" to "Room (WorkManager database), not exported",
        // FEAT-016 3.0 B3 (FEAT-026-T06): Google's diagnostic logger, brought by the Play Billing Library (T01 V2).
        "com.google.android.datatransport.runtime.backends.TransportBackendDiscovery" to "FEAT-026: Billing Library diagnostic logger (Google data transport), not exported",
        "com.google.android.datatransport.runtime.scheduling.jobscheduling.JobInfoSchedulerService" to "FEAT-026: Billing Library diagnostic logger upload job, system job scheduler only, not exported",
    )
    private val reviewedReceivers = mapOf(
        "androidx.profileinstaller.ProfileInstallReceiver" to "AndroidX profile installer, exported with the DUMP permission",
        "androidx.work.impl.utils.ForceStopRunnable\$BroadcastReceiver" to "WorkManager (ad SDK)",
        "androidx.work.impl.background.systemalarm.ConstraintProxy\$BatteryChargingProxy" to "WorkManager (ad SDK), disabled",
        "androidx.work.impl.background.systemalarm.ConstraintProxy\$BatteryNotLowProxy" to "WorkManager (ad SDK), disabled",
        "androidx.work.impl.background.systemalarm.ConstraintProxy\$StorageNotLowProxy" to "WorkManager (ad SDK), disabled",
        "androidx.work.impl.background.systemalarm.ConstraintProxy\$NetworkStateProxy" to "WorkManager (ad SDK), disabled",
        "androidx.work.impl.background.systemalarm.RescheduleReceiver" to "WorkManager (ad SDK), disabled",
        "androidx.work.impl.background.systemalarm.ConstraintProxyUpdateReceiver" to "WorkManager (ad SDK)",
        "androidx.work.impl.diagnostics.DiagnosticsReceiver" to "WorkManager (ad SDK), exported with the DUMP permission",
        "com.google.android.datatransport.runtime.scheduling.jobscheduling.AlarmManagerSchedulerBroadcastReceiver" to "FEAT-026: Billing Library diagnostic logger retry alarm, not exported (FEAT-016 3.0 B3)",
    )
    private val exportedOk = setOf("androidx.profileinstaller.ProfileInstallReceiver", "androidx.work.impl.diagnostics.DiagnosticsReceiver",
        "androidx.work.impl.background.systemjob.SystemJobService")
    private val reviewedQueries = mapOf(
        "action:android.media.action.IMAGE_CAPTURE" to "FEAT-001: find a camera app",
        "action:android.intent.action.PROCESS_TEXT data.mimeType:text/plain" to "Flutter engine text processing",
        "action:android.intent.action.VIEW category:android.intent.category.BROWSABLE data.scheme:https" to "FEAT-025: ad click-out and the policy link open the browser",
        "action:android.support.customtabs.action.CustomTabsService" to "FEAT-025: ad SDK opens ad landing pages in a custom tab",
        "action:android.intent.action.INSERT data.mimeType:vnd.android.cursor.dir/event" to "FEAT-025: ad SDK (rich-media calendar action), only on an ad tap",
        "action:android.intent.action.VIEW data.scheme:sms" to "FEAT-025: ad SDK (click-to-message ad), only on an ad tap",
        "action:android.intent.action.DIAL data.path:tel:" to "FEAT-025: ad SDK (click-to-call ad), only on an ad tap",
        "package:com.android.vending" to "FEAT-025: ad SDK (Play Store ad landing)",
        // FEAT-016 3.0 B2 (FEAT-026-T06): declared by the Play Billing Library (T01 V2).
        "action:com.android.vending.billing.InAppBillingService.BIND" to "FEAT-026: bind to Google Play's billing service (IPC to the Play Store app)",
        "action:com.google.android.apps.play.billingtestcompanion.BillingOverrideService.BIND" to "FEAT-026: Google's billing test companion app, if installed (testing only)",
    )
    // FEAT-016 2.0 F3: the only entries the app manifest may strip with tools:node="remove" (G0, OQ-T3).
    private val namedRemovals = mapOf(
        "android.permission.ACCESS_ADSERVICES_TOPICS" to "FEAT-025 OQ-T3: ads are non-personalised, no Topics API",
        "android.permission.ACCESS_ADSERVICES_ATTRIBUTION" to "FEAT-025 OQ-T3: no attribution reporting",
    )
    private fun parse(f: File) = DocumentBuilderFactory.newInstance().apply { isNamespaceAware = true }
        .newDocumentBuilder().parse(f).documentElement
    private fun Element.all(tag: String) = getElementsByTagName(tag).let { l -> (0 until l.length).map { l.item(it) as Element } }
    private fun Element.a(name: String) = getAttributeNS(android, name)
    private fun Element.children() = childNodes.let { l -> (0 until l.length).map { l.item(it) }.filterIsInstance<Element>() }
    private fun Element.authorities() = a("authorities").split(';').map { it.trim() }
    private fun Element.pathsResource() = all("meta-data").filter { it.a("name") == "android.support.FILE_PROVIDER_PATHS" }.map { it.a("resource") }

    private fun Element.querySig(): String = if (tagName == "package") "package:${a("name")}" else children().map { c ->
        when (c.tagName) {
            "action", "category" -> "${c.tagName}:${c.a("name")}"
            "data" -> listOf("scheme", "host", "path", "mimeType").filter { c.a(it).isNotEmpty() }.joinToString(",") { "data.$it:${c.a(it)}" }
            else -> c.tagName
        }
    }.sorted().joinToString(" ")

    private fun problems(root: Element, camera: Element, share: Element, rules: Element, src: Element): List<String> {
        val id = applicationId.get()
        val problems = mutableListOf<String>()

        // FEAT-016 FR-8: the reviewed set of permissions (T01 H3: release APK, 2026-11-26), each with a note.
        // FEAT-016 2.0 F1 (FEAT-025-T04): the ads build adds the ad SDK's permissions found in
        // FEAT-025-T01 V2 and accepted at G0; Topics and Attribution are removed by name (F3, T07).
        val reviewed = mapOf(
            "android.permission.WRITE_EXTERNAL_STORAGE" to "FEAT-007: Save on Android 9 only (maxSdkVersion 28)",
            "$id.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION" to "AndroidX core: protects the app's own non-exported receivers",
            "android.permission.INTERNET" to "FEAT-025: ad SDK and consent platform only; ExactSize code makes no network call",
            "android.permission.ACCESS_NETWORK_STATE" to "FEAT-025: ad SDK checks connectivity before loading an ad",
            "com.google.android.gms.permission.AD_ID" to "FEAT-025: ad SDK reads the advertising ID (declared in Data safety)",
            "android.permission.ACCESS_ADSERVICES_AD_ID" to "FEAT-025: ad SDK, Privacy Sandbox ad ID (declared in Data safety)",
            "android.permission.WAKE_LOCK" to "FEAT-025: ad SDK measurement module and WorkManager",
            "android.permission.FOREGROUND_SERVICE" to "FEAT-025: WorkManager (pulled in by the ad SDK)",
            // FEAT-016 3.0 B1 (FEAT-026-T06, T01 V2).
            "com.android.vending.BILLING" to "FEAT-026: Google Play Billing for the one-time ad-free purchase; IPC to the Play Store app",
        )
        val network = mapOf("android.permission.ACCESS_WIFI_STATE" to "reads the Wi-Fi state")
        val banned = setOf("android.permission.CAMERA", "android.permission.READ_EXTERNAL_STORAGE", "android.permission.ACCESS_MEDIA_LOCATION",
            "android.permission.MANAGE_EXTERNAL_STORAGE",
            // FEAT-016 2.0 F1: still refused in the ads build.
            "android.permission.ACCESS_FINE_LOCATION", "android.permission.ACCESS_COARSE_LOCATION", "android.permission.ACCESS_BACKGROUND_LOCATION",
            "android.permission.READ_PHONE_STATE", "android.permission.QUERY_ALL_PACKAGES",
            "android.permission.READ_CONTACTS", "android.permission.WRITE_CONTACTS", "android.permission.GET_ACCOUNTS")
        for (tag in listOf("uses-permission", "uses-permission-sdk-23")) {
            for (p in root.all(tag)) {
                val name = p.a("name")
                if (name in banned || name.startsWith("android.permission.READ_MEDIA_")) {
                    problems += "Banned permission $name in the merged manifest (FEAT-001 FR-18, FEAT-007 FR-8, FEAT-016 FR-8). Find the dependency that adds it; do not strip it with tools:node=\"remove\". $followFr12"
                } else if (name in network) {
                    problems += "Permission $name ($tag) ${network[name]}: ExactSize never uses the network (FEAT-016 FR-8). Find the dependency that adds it; do not strip it with tools:node=\"remove\". $followFr12"
                } else if (name !in reviewed) {
                    problems += "Permission $name ($tag) is not on the reviewed list (FEAT-016 FR-8). $followFr12"
                }
                if (name == "android.permission.WRITE_EXTERNAL_STORAGE" && (p.a("maxSdkVersion").toIntOrNull() ?: Int.MAX_VALUE) > 28) {
                    problems += "WRITE_EXTERNAL_STORAGE must have android:maxSdkVersion=\"28\" or lower (found \"${p.a("maxSdkVersion")}\") (FEAT-007 FR-8)."
                }
            }
        }

        val providers = root.all("provider")
        for (p in providers.filter { it.a("exported") == "true" }) problems += "Provider ${p.a("authorities")} must not be exported (FEAT-007 NFR-5)."
        val expected = mapOf("$id.camera" to "@xml/camera_paths", "$id.share" to "@xml/share_paths")
        for ((auth, res) in expected) {
            val found = providers.filter { auth in it.authorities() }
            if (found.size != 1) problems += "Expected one FileProvider with authority $auth (found ${found.size})."
            for (p in found) {
                if (p.a("exported") != "false") problems += "FileProvider $auth must have android:exported=\"false\" (found \"${p.a("exported")}\")."
                if (p.pathsResource() != listOf(res)) problems += "FileProvider $auth must use only $res (found ${p.pathsResource()})."
            }
        }
        for (p in providers.filter { it.pathsResource().isNotEmpty() && it.authorities().none { a -> a in expected } }) {
            problems += "Unexpected FileProvider ${p.a("authorities")}: only the camera and share FileProviders may exist (FEAT-007 FR-18)."
        }

        fun onlyPath(r: Element, path: String) = r.children().let { it.size == 1 && it[0].tagName == "cache-path" && it[0].getAttribute("path") == path }
        fun describe(r: Element) = r.children().map { "<${it.tagName} path=\"${it.getAttribute("path")}\">" }
        if (!onlyPath(camera, "camera/")) problems += "camera_paths.xml must hold exactly one <cache-path path=\"camera/\"/> (found ${describe(camera)})."
        if (!onlyPath(share, "exactsize_share/")) problems += "share_paths.xml must hold exactly one <cache-path path=\"exactsize_share/\"/> (found ${describe(share)})."

        // FEAT-016 2.0 F2: components and queries must be reviewed; only listed ones may be exported.
        val app0 = root.all("application").first()
        for ((tag, listed) in listOf("provider" to reviewedProviders, "service" to reviewedServices, "receiver" to reviewedReceivers)) {
            for (c in app0.children().filter { it.tagName == tag }) {
                val name = c.a("name")
                if (name !in listed) problems += "Unreviewed $tag $name in the merged manifest (FEAT-016 FR-8, F2). Review it, then add it with a note to the $tag list in checkMergedManifest. $followFr12"
                if (tag != "provider" && c.a("exported") == "true" && name !in exportedOk) problems += "Exported $tag $name is not allowed (FEAT-016 FR-8, F2). $followFr12"
            }
        }
        for (q in root.all("queries").flatMap { it.children() }) {
            val sig = q.querySig()
            if (sig !in reviewedQueries) problems += "Unreviewed <queries> entry \"$sig\" (FEAT-016 FR-8, F2). $followFr12"
        }
        // FEAT-016 2.0 F3: tools:node="remove" only for the named list.
        for (e in src.getElementsByTagName("*").let { l -> (0 until l.length).map { l.item(it) as Element } }) {
            val node = e.getAttributeNS(tools, "node")
            if ((node == "remove" || node == "removeAll") && e.a("name") !in namedRemovals) {
                problems += "tools:node=\"$node\" on ${e.tagName} ${e.a("name")} is not on the named removal list (FEAT-016 FR-8, F3). $followFr12"
            }
        }

        val capture = root.all("queries").flatMap { it.all("action") }.any { it.a("name") == "android.media.action.IMAGE_CAPTURE" }
        if (!capture) problems += "The <queries> entry for android.media.action.IMAGE_CAPTURE is missing (FEAT-001 FR-5)."

        // FEAT-016-T03 (FR-17): no app data in cloud backup (allowBackup, API 28-30) or in cloud
        // backup and device transfer (dataExtractionRules, API 31+).
        val app = root.all("application").first()
        val domains = listOf("root", "file", "database", "sharedpref", "external")
        val backupOff = app.a("allowBackup") == "false" && app.a("dataExtractionRules") == "@xml/data_extraction_rules" &&
            listOf("cloud-backup", "device-transfer").all { section ->
                val excluded = rules.all(section).flatMap { it.all("exclude") }.filter { it.getAttribute("path") == "." }.map { it.getAttribute("domain") }.toSet()
                rules.all(section).size == 1 && excluded.containsAll(domains) && rules.all(section).flatMap { it.all("include") }.isEmpty()
            }
        if (!backupOff) {
            problems += "Backup is not disabled for app data (FEAT-016 FR-17): need android:allowBackup=\"false\", android:dataExtractionRules=\"@xml/data_extraction_rules\" (found \"${app.a("allowBackup")}\", \"${app.a("dataExtractionRules")}\") and all of $domains excluded with path \".\" in both <cloud-backup> and <device-transfer>, with no <include>. $followFr12"
        }

        // FEAT-001-T24 (FR-20, AC-8.3): only the launcher and the single-image share target are exported.
        for (act in root.all("activity").filter { it.a("exported") == "true" }) {
            val filters = act.all("intent-filter").map { f -> f.all("action").map { it.a("name") }.toSet() to f.all("data").map { it.a("mimeType") }.toSet() }
            val allowed = when (act.a("name").substringAfterLast('.')) {
                "MainActivity" -> filters == listOf(setOf("android.intent.action.MAIN") to emptySet<String>())
                "ShareTargetActivity" -> filters == listOf(setOf("android.intent.action.SEND") to setOf("image/*"))
                else -> false
            }
            if (!allowed) problems += "Exported activity ${act.a("name")} with filters $filters is not allowed: only MainActivity (launcher) and ShareTargetActivity (one SEND image/* filter, no SEND_MULTIPLE) may be exported (FEAT-001 FR-20, AC-8.3)."
        }
        return problems
    }

    @TaskAction
    fun check() {
        val problems = problems(parse(manifest.get().asFile), parse(cameraPaths.get().asFile), parse(sharePaths.get().asFile), parse(backupRules.get().asFile),
            parse(sourceManifest.get().asFile)).toMutableList()

        // Self-test (FEAT-007-T04, FEAT-016-T02): each broken copy must be refused; a permission
        // mutation must be refused with a message that names the permission and points to FR-12.
        fun write(r: Element) = r.all("uses-permission").first { it.a("name") == "android.permission.WRITE_EXTERNAL_STORAGE" }
        fun share(r: Element) = r.all("provider").first { "${applicationId.get()}.share" in it.authorities() }
        fun ask(r: Element, tag: String, name: String) =
            r.appendChild(r.ownerDocument.createElement(tag).also { it.setAttributeNS(android, "android:name", name) })
        val namedIn = mapOf(
            "ACCESS_FINE_LOCATION added" to "android.permission.ACCESS_FINE_LOCATION",
            "READ_PHONE_STATE as uses-permission-sdk-23" to "android.permission.READ_PHONE_STATE",
            "QUERY_ALL_PACKAGES added" to "android.permission.QUERY_ALL_PACKAGES",
            "unknown permission added" to "[PLACEHOLDER].permission.UNREVIEWED",
            "unknown provider added" to "[PLACEHOLDER].UnreviewedProvider",
            "unknown queries intent added" to "[PLACEHOLDER].action.UNREVIEWED",
            "unknown billing-like permission added" to "com.android.vending.[PLACEHOLDER]",
            "unknown billing queries intent added" to "com.android.vending.billing.[PLACEHOLDER].BIND",
            "listed receiver exported" to "androidx.work.impl.utils.ForceStopRunnable\$BroadcastReceiver",
            "unlisted tools:node remove" to "[PLACEHOLDER].permission.STRIPPED",
        )
        fun add(parent: Element, tag: String, name: String, exported: String? = null) =
            parent.appendChild(parent.ownerDocument.createElement(tag).also { e ->
                e.setAttributeNS(android, "android:name", name)
                if (exported != null) e.setAttributeNS(android, "android:exported", exported)
            }) as Element
        val mutations: List<Pair<String, (Element, Element, Element, Element) -> Unit>> = listOf(
            "WRITE uncapped" to { r, _, _, _ -> write(r).removeAttributeNS(android, "maxSdkVersion") },
            "WRITE capped at 29" to { r, _, _, _ -> write(r).setAttributeNS(android, "android:maxSdkVersion", "29") },
            "third FileProvider" to { r, _, _, _ ->
                val copy = share(r).cloneNode(true) as Element
                copy.setAttributeNS(android, "android:authorities", "${applicationId.get()}.other")
                share(r).parentNode.appendChild(copy)
            },
            ".share exported" to { r, _, _, _ -> share(r).setAttributeNS(android, "android:exported", "true") },
            "second path in share_paths.xml" to { _, s, _, _ ->
                s.appendChild(s.ownerDocument.createElement("files-path").also { it.setAttribute("name", "x"); it.setAttribute("path", "") })
            },
            "ACCESS_FINE_LOCATION added" to { r, _, _, _ -> ask(r, "uses-permission", "android.permission.ACCESS_FINE_LOCATION") },
            "READ_PHONE_STATE as uses-permission-sdk-23" to { r, _, _, _ -> ask(r, "uses-permission-sdk-23", "android.permission.READ_PHONE_STATE") },
            "QUERY_ALL_PACKAGES added" to { r, _, _, _ -> ask(r, "uses-permission", "android.permission.QUERY_ALL_PACKAGES") },
            "unknown permission added" to { r, _, _, _ -> ask(r, "uses-permission", "[PLACEHOLDER].permission.UNREVIEWED") },
            "allowBackup removed" to { r, _, _, _ -> r.all("application").first().removeAttributeNS(android, "allowBackup") },
            "allowBackup true" to { r, _, _, _ -> r.all("application").first().setAttributeNS(android, "android:allowBackup", "true") },
            "dataExtractionRules missing" to { r, _, _, _ -> r.all("application").first().removeAttributeNS(android, "dataExtractionRules") },
            "device-transfer loses one exclude" to { _, _, b, _ ->
                b.all("device-transfer").first().all("exclude").first().let { it.parentNode.removeChild(it) }
            },
            "unknown provider added" to { r, _, _, _ -> add(r.all("application").first(), "provider", "[PLACEHOLDER].UnreviewedProvider", "false") },
            "unknown queries intent added" to { r, _, _, _ ->
                val intent = r.all("queries").first().appendChild(r.ownerDocument.createElement("intent")) as Element
                add(intent, "action", "[PLACEHOLDER].action.UNREVIEWED")
            },
            "unknown billing-like permission added" to { r, _, _, _ -> ask(r, "uses-permission", "com.android.vending.[PLACEHOLDER]") },
            "unknown billing queries intent added" to { r, _, _, _ ->
                val intent = r.all("queries").first().appendChild(r.ownerDocument.createElement("intent")) as Element
                add(intent, "action", "com.android.vending.billing.[PLACEHOLDER].BIND")
            },
            "listed receiver exported" to { r, _, _, _ -> add(r.all("application").first(), "receiver", "androidx.work.impl.utils.ForceStopRunnable\$BroadcastReceiver", "true") },
            "unlisted tools:node remove" to { _, _, _, m ->
                add(m, "uses-permission", "[PLACEHOLDER].permission.STRIPPED").setAttributeNS(tools, "tools:node", "remove")
            },
        )
        for ((label, mutate) in mutations) {
            val r = parse(manifest.get().asFile)
            val s = parse(sharePaths.get().asFile)
            val b = parse(backupRules.get().asFile)
            val m = parse(sourceManifest.get().asFile)
            try {
                mutate(r, s, b, m)
            } catch (e: NoSuchElementException) {
                problems += "Self-test \"$label\" could not run: ${e.message}"
                continue
            }
            val found = problems(r, parse(cameraPaths.get().asFile), s, b, m)
            if (found.isEmpty()) problems += "Self-test failed: a merged manifest with \"$label\" was not refused."
            val name = namedIn[label]
            if (name != null && found.none { name in it && followFr12 in it }) {
                problems += "Self-test failed: \"$label\" was refused without naming $name and pointing to FEAT-016 FR-12."
            }
        }

        if (problems.isNotEmpty()) throw GradleException("checkMergedManifest failed:\n- " + problems.joinToString("\n- "))
        marker.get().asFile.apply { parentFile.mkdirs(); writeText("OK ${mutations.size} self-test mutations refused\n") }
        logger.lifecycle("checkMergedManifest: OK (${mutations.size} self-test mutations refused)")
    }
}

// FEAT-016-T04 (FR-10 Gradle half, FR-11, NFR-5): every external module on the release runtime
// classpath must be on a reviewed list with a network, data and permissions note. Versions are not
// listed, so a version bump passes; a new group:module fails the release build. Flutter plugin
// subprojects are skipped (the Dart list, FEAT-016-T05, covers them). Self-tests: a planted module
// is refused, and an entry with an empty note is refused. Writes a marker file for CI.
abstract class CheckReviewedDependencies : DefaultTask() {
    @get:Input abstract val modules: SetProperty<String>
    @get:InputFile abstract val reviewed: RegularFileProperty
    @get:OutputFile abstract val marker: RegularFileProperty

    private val followFr12 = "Follow FEAT-016 FR-12 (docs/features/FEAT-016-on-device-privacy/claims.md)."

    /** `group:module  # note` lines; blank lines and lines starting with # are skipped. */
    private fun parse(lines: List<String>, problems: MutableList<String>): Set<String> = lines.map { it.trim() }
        .filter { it.isNotEmpty() && !it.startsWith("#") }
        .mapNotNull { line ->
            val name = line.substringBefore('#').trim()
            val note = if ('#' in line) line.substringAfter('#').trim() else ""
            if (note.isEmpty()) {
                problems += "Reviewed entry \"$name\" has no note. Write \"# network: ...; data: ...; permissions: ...\". $followFr12"
                null
            } else name
        }.toSet()

    private fun unlisted(found: Set<String>, listed: Set<String>) = (found - listed).sorted()
        .map { "New dependency $it. Review network, data and permissions, then add it with a note to android/app/reviewed_dependencies.txt. $followFr12" }

    @TaskAction
    fun check() {
        val problems = mutableListOf<String>()
        val listed = parse(reviewed.get().asFile.readLines(), problems)
        val found = modules.get()
        problems += unlisted(found, listed)

        // Self-tests (AC-4.4): a planted module and an entry without a note must be refused.
        val planted = "[PLACEHOLDER_GROUP]:planted"
        if (unlisted(found + planted, listed).none { planted in it && followFr12 in it }) problems += "Self-test failed: $planted was not refused."
        val noteProblems = mutableListOf<String>()
        parse(listOf("[PLACEHOLDER_GROUP]:no-note  #"), noteProblems)
        if (noteProblems.isEmpty()) problems += "Self-test failed: an entry with an empty note was not refused."

        if (problems.isNotEmpty()) throw GradleException("checkReviewedDependencies failed:\n- " + problems.joinToString("\n- "))
        marker.get().asFile.apply { parentFile.mkdirs(); writeText("OK ${found.size} modules reviewed\n") }
        logger.lifecycle("checkReviewedDependencies: OK (${found.size} modules reviewed, 2 self-tests refused)")
    }
}

// FEAT-025-T10 (FR-37, tech section 7.3): release must carry real ad IDs, debug and profile only
// Google's sample IDs. The app ID comes from the manifest placeholder; the banner ID from the
// dart-defines Flutter passes to Gradle (base64 entries, comma-separated). Self-tests plant each
// wrong combination and expect a refusal with the PRD section 8 message.
abstract class CheckAdIds : DefaultTask() {
    @get:Input abstract val buildType: Property<String>
    @get:Input abstract val appId: Property<String>
    @get:Input @get:Optional abstract val dartDefines: Property<String>

    private val sample = "ca-app-pub-3940256099942544"
    private val help = "Release IDs go in android/local.properties (exactsize.adsAppId) and ads.env.json " +
        "(--dart-define-from-file=ads.env.json), or the CI repository variables; never in code or docs."

    private fun banner(defines: String?): String = (defines ?: "").split(',').filter { it.isNotBlank() }
        .map { String(Base64.getDecoder().decode(it)) }
        .firstOrNull { it.startsWith("EXACTSIZE_ADS_BANNER_ID=") }?.substringAfter('=') ?: ""

    private fun problems(type: String, app: String, bannerId: String): List<String> {
        val p = mutableListOf<String>()
        if (type == "release") {
            if (!Regex("""^ca-app-pub-\d+~\d+$""").matches(app) || app.startsWith(sample)) p += "Release build uses a test ad unit. App ID is missing, a placeholder or Google's sample (FEAT-025 FR-37). $help"
            if (!Regex("""^ca-app-pub-\d+/\d+$""").matches(bannerId) || bannerId.startsWith(sample)) p += "Release build uses a test ad unit. Banner ID is missing, a placeholder or Google's sample (FEAT-025 FR-37). $help"
        } else if (!app.startsWith(sample) || (bannerId.isNotEmpty() && !bannerId.startsWith(sample))) {
            p += "Debug build uses a live ad unit (FEAT-025 FR-37). Debug and profile builds use only Google's sample IDs."
        }
        return p
    }

    @TaskAction
    fun check() {
        val problems = problems(buildType.get(), appId.get(), banner(dartDefines.orNull)).toMutableList()
        val realApp = "ca-app-pub-1111111111111111~2222222222" // shape only, not a real ID
        val realBanner = "ca-app-pub-1111111111111111/2222222222"
        for ((label, args) in listOf(
            "release with the sample app ID" to Triple("release", "$sample~3347511713", realBanner),
            "release with [PLACEHOLDER]" to Triple("release", "[PLACEHOLDER]", realBanner),
            "release with an empty banner ID" to Triple("release", realApp, ""),
            "debug with a non-sample app ID" to Triple("debug", realApp, ""),
        )) {
            if (problems(args.first, args.second, args.third).isEmpty()) problems += "Self-test failed: $label was not refused."
        }
        if (problems(buildType.get(), realApp, realBanner).let { buildType.get() == "release" && it.isNotEmpty() }) problems += "Self-test failed: real-shaped IDs were refused."
        if (problems.isNotEmpty()) throw GradleException("checkAdIds failed:\n- " + problems.joinToString("\n- "))
        logger.lifecycle("checkAdIds: OK (${buildType.get()}, 4 self-tests refused)")
    }
}

androidComponents {
    onVariants { variant ->
        val name = variant.name.replaceFirstChar { it.uppercase() }
        val ids = tasks.register<CheckAdIds>("checkAdIds$name") {
            buildType.set(variant.buildType ?: variant.name)
            appId.set(variant.manifestPlaceholders.getting("adsAppId"))
            dartDefines.set(providers.gradleProperty("dart-defines"))
        }
        tasks.matching { it.name == "assemble$name" || it.name == "bundle$name" }.configureEach { dependsOn(ids) }
    }
    onVariants(selector().withBuildType("release")) { variant ->
        val check = tasks.register<CheckMergedManifest>("checkMergedManifest") {
            manifest.set(variant.artifacts.get(SingleArtifact.MERGED_MANIFEST))
            cameraPaths.set(layout.projectDirectory.file("src/main/res/xml/camera_paths.xml"))
            sharePaths.set(layout.projectDirectory.file("src/main/res/xml/share_paths.xml"))
            backupRules.set(layout.projectDirectory.file("src/main/res/xml/data_extraction_rules.xml"))
            sourceManifest.set(layout.projectDirectory.file("src/main/AndroidManifest.xml"))
            applicationId.set(variant.applicationId)
            marker.set(layout.buildDirectory.file("outputs/privacy/checkMergedManifest.ok"))
        }
        val deps = tasks.register<CheckReviewedDependencies>("checkReviewedDependencies") {
            // The resolved graph, not artifacts: artifact selection is ambiguous for plugin subprojects.
            modules.set(variant.runtimeConfiguration.incoming.resolutionResult.rootComponent.map { root ->
                val seen = mutableSetOf<org.gradle.api.artifacts.result.ResolvedComponentResult>()
                val todo = ArrayDeque(listOf(root))
                while (todo.isNotEmpty()) {
                    val c = todo.removeFirst()
                    if (!seen.add(c)) continue
                    c.dependencies.filterIsInstance<org.gradle.api.artifacts.result.ResolvedDependencyResult>().forEach { todo.add(it.selected) }
                }
                seen.mapNotNull { (it.id as? ModuleComponentIdentifier)?.let { m -> "${m.group}:${m.module}" } }.toSet()
            })
            reviewed.set(layout.projectDirectory.file("reviewed_dependencies.txt"))
            marker.set(layout.buildDirectory.file("outputs/privacy/checkReviewedDependencies.ok"))
        }
        tasks.matching { it.name == "assembleRelease" || it.name == "bundleRelease" }.configureEach { dependsOn(check, deps) }
    }
}
