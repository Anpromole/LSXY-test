#include <cabbird/sdk/localization.hpp>
#include "plugin_metadata.hpp"

#include <atomic>
#include <memory>
#include <string>

namespace {
using cabbird::sdk::Ok;
using cabbird::sdk::StringView;
using cabbird::sdk::Succeeded;

struct Plugin {
    const CabbirdUiServiceV1* ui{};
    const CabbirdWindowServiceV1* windows{};
    CabbirdGenerationHandleV1 window{};
    cabbird::sdk::Localizer text;
    std::string title;
    std::atomic<std::uint64_t> ticks{};
};

CabbirdStatusV1 Failed() noexcept { return {CABBIRD_STATUS_V1_FAILED, 0, {}}; }

// Lifecycle: query public services once; a failed Load owns and frees its context
CabbirdStatusV1 CABBIRD_CALL Load(const CabbirdHostApiV1* host, void** context) {
    if (host == nullptr || context == nullptr)
        return {CABBIRD_STATUS_V1_INVALID_ARGUMENT, 0, {}};
    *context = nullptr;
    try {
        auto plugin = std::make_unique<Plugin>();
        const cabbird::sdk::Host services(host);
        plugin->ui = services.Query<CabbirdUiServiceV1>(CABBIRD_UI_SERVICE_V1_ID).get();
        plugin->windows = services.Query<CabbirdWindowServiceV1>(CABBIRD_WINDOW_SERVICE_V1_ID).get();
        constexpr auto text_size = offsetof(CabbirdUiServiceV1, text) +
            sizeof(decltype(CabbirdUiServiceV1::text));
        if (plugin->ui == nullptr || plugin->ui->struct_size < text_size ||
            plugin->ui->text == nullptr || plugin->windows == nullptr ||
            plugin->windows->struct_size < sizeof(CabbirdWindowServiceV1) ||
            plugin->windows->register_window == nullptr || plugin->windows->release_window == nullptr ||
            plugin->windows->state == nullptr || plugin->windows->begin == nullptr ||
            plugin->windows->end == nullptr)
            return {CABBIRD_STATUS_V1_UNAVAILABLE, 0, {}};
        plugin->text = cabbird::sdk::Localizer(host);
        plugin->title = plugin->text.Text("window.title", "My Plugin");
        *context = plugin.release();
        return Ok();
    } catch (...) { return Failed(); }
}

CabbirdStatusV1 CABBIRD_CALL Start(void* context) {
    try {
        auto& plugin = *static_cast<Plugin*>(context);
        plugin.ticks.store(0, std::memory_order_relaxed);
        CabbirdWindowSpecV1 spec{};
        spec.struct_size = sizeof(spec);
        spec.id = StringView("main");
        spec.title = StringView(plugin.title);
        spec.initial_width = 320;
        spec.initial_height = 120;
        spec.default_open = 1;
        return plugin.windows->register_window(plugin.windows->user, &spec, &plugin.window);
    } catch (...) { return Failed(); }
}

CabbirdStatusV1 CABBIRD_CALL Stop(void* context, std::uint32_t) {
    try {
        auto& plugin = *static_cast<Plugin*>(context);
        if (plugin.window.id == 0) return Ok();
        const auto status = plugin.windows->release_window(plugin.windows->user, plugin.window);
        plugin.window = {};
        return status;
    } catch (...) { return Failed(); }
}

void CABBIRD_CALL Unload(void* context) noexcept { delete static_cast<Plugin*>(context); }

// Game: only temporary runtime state crosses to Render, through an atomic value
void CABBIRD_CALL Update(void* context, double) noexcept {
    static_cast<Plugin*>(context)->ticks.fetch_add(1, std::memory_order_relaxed);
}

void CABBIRD_CALL Draw(void* context, const CabbirdUiServiceV1*) {
    try {
        auto& plugin = *static_cast<Plugin*>(context);
        CabbirdWindowStateV1 state{};
        state.struct_size = sizeof(state);
        if (!Succeeded(plugin.windows->state(plugin.windows->user, plugin.window, &state)) ||
            state.open == 0) return;
        int visible{};
        if (!Succeeded(plugin.windows->begin(plugin.windows->user, plugin.window, 0, &visible))) return;
        // End must run even when the window is collapsed or formatting throws
        struct EndWindow {
            Plugin& plugin;
            ~EndWindow() { (void)plugin.windows->end(plugin.windows->user, plugin.window); }
        } end{plugin};
        if (visible == 0) return;
        const auto ticks = std::to_string(plugin.ticks.load(std::memory_order_relaxed));
        const std::string_view arguments[]{ticks};
        const auto label = plugin.text.Format("ticks.count", "Game updates: {0}", arguments);
        plugin.ui->text(plugin.ui->user, StringView(label));
    } catch (...) {}
}
}

CABBIRD_SDK_EXPORT CabbirdStatusV1 CABBIRD_CALL CabbirdPluginEntryV1(
    CabbirdPluginDescriptorV1* descriptor) {
    if (descriptor == nullptr || descriptor->struct_size < sizeof(*descriptor))
        return {CABBIRD_STATUS_V1_INVALID_ARGUMENT, 0, {}};
    *descriptor = {
        sizeof(*descriptor), CABBIRD_PLUGIN_API_V1_MAJOR, CABBIRD_PLUGIN_API_V1_MINOR,
        StringView(plugin_metadata::id), StringView(plugin_metadata::name),
        StringView(plugin_metadata::author), StringView(plugin_metadata::version),
        Load, Start, Stop, Unload, Update, Draw};
    return Ok();
}
