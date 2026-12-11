// SPDX-License-Identifier: Apache-2.0
// Dock glass optics. Contributors: Kyant (2025), Liugt (2026).
#include <EGL/egl.h>
#include <GLES3/gl3.h>
#include <native_window/external_window.h>
#include <napi/native_api.h>
#include <array>
#include <atomic>
#include <charconv>
#include <cmath>
#include <memory>
#include <vector>

namespace {
constexpr char VERTEX[] = R"(#version 300 es
out vec2 uv;
void main() {
    vec2 p = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
    uv = vec2(p.x, 1.0 - p.y);
    gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
})";

constexpr char FRAGMENT[] = R"(#version 300 es
precision highp float;
in vec2 uv;
uniform sampler2D backdrop;
uniform sampler2D tabs;
uniform vec4 panel; // lens center relative to tab row, panel scale X/Y, px per vp
uniform vec4 rect; // snapshot-relative center and rendered size, px
uniform vec4 optics; // edge width, inward displacement, dispersion, content scale
uniform bool bgra;
out vec4 color;

vec4 sampleAt(vec2 point) {
    vec4 c = texture(backdrop, point / vec2(textureSize(backdrop, 0)));
    return bgra ? c.bgra : c;
}

// Keep the native dock visible through the page sample. The real tab row
// stays above this texture, so only its chromatic fringe belongs here.
float tabCoverage(vec2 pos, vec2 size) {
    vec2 st = pos / size + 0.5;
    if (any(lessThan(st, vec2(0.0))) || any(greaterThan(st, vec2(1.0)))) return 0.0;
    return texture(tabs, st).a;
}

vec4 withTabs(vec4 page, vec2 p, float edge) {
    vec2 size = vec2(textureSize(tabs, 0));
    vec2 local = (p + vec2(panel.x, 0.0)) / panel.yz;
    float radius = size.y * 0.5;
    float barEdge = radius - length(vec2(max(abs(local.x) - (size.x * 0.5 - radius), 0.0), local.y));
    float inside = smoothstep(-1.0, 1.0, barEdge);
    float rim = 1.0 - smoothstep(0.0, optics.x, edge);
    // Fade the entire premultiplied snapshot, including its alpha. A fixed
    // coverage floor would print sharp page text over the frosted dock.
    page *= mix(1.0, 0.62, inside) * rim;

    // Sample actual icon and text coverage along the lens radius. Remove
    // common coverage to avoid a second, displaced monochrome glyph.
    vec2 direction = p / max(length(p), 1.0);
    vec2 offset = direction * panel.w * optics.z * (0.65 + 0.55 * rim);
    vec3 channels = vec3(tabCoverage(local + offset, size), tabCoverage(local, size),
                         tabCoverage(local - offset, size));
    vec3 fringe = channels - min(channels.r, min(channels.g, channels.b));
    float amount = max(fringe.r, max(fringe.g, fringe.b));
    vec4 spectral = vec4(fringe, amount) * (0.55 * rim);
    return spectral + page * (1.0 - spectral.a);
}

void main() {
    vec2 halfSize = rect.zw * 0.5;
    vec2 p = (uv - 0.5) * rect.zw;
    // Capsule SDF and its analytic gradient. Narrow slots can be taller than wide.
    float radius = min(halfSize.x, halfSize.y);
    vec2 axis = max(halfSize - radius, vec2(0.0));
    vec2 delta = p - clamp(p, -axis, axis);
    float dist = length(delta);
    float edge = radius - dist;
    // Only draw the rim. The center shows the native dock below this layer,
    // with no unblurred page pixels or duplicate tab glyphs.
    if (edge < 0.0 || edge >= optics.x) {
        color = vec4(0.0);
    } else {
        vec2 base = rect.xy + p / optics.w;
        float t = 1.0 - edge / optics.x;
        vec2 bend = -optics.y * (1.0 - sqrt(max(0.0, 1.0 - t*t))) * delta / max(dist, 0.0001);
        vec2 q = base + bend / optics.w;
        vec2 stepPx = bend * optics.z * (p.x * p.y) / (halfSize.x * halfSize.y) / 3.0;
        vec4 red = sampleAt(q + 3.0 * stepPx);
        vec4 orange = sampleAt(q + 2.0 * stepPx);
        vec4 yellow = sampleAt(q + stepPx);
        vec4 green = sampleAt(q);
        vec4 cyan = sampleAt(q - stepPx);
        vec4 blue = sampleAt(q - 2.0 * stepPx);
        vec4 violet = sampleAt(q - 3.0 * stepPx);
        vec3 rgb = vec3((2.0 * (red.r + orange.r + yellow.r) + violet.r) / 7.0,
                        (orange.g + 2.0 * (yellow.g + green.g + cyan.g)) / 7.0,
                        (cyan.b + blue.b + violet.b) / 3.0);
        float alpha = (red.a + orange.a + yellow.a + green.a + cyan.a + blue.a + violet.a) / 7.0;
        color = withTabs(vec4(min(rgb, vec3(alpha)), alpha), p, edge) * smoothstep(0.0, 1.0, edge);
    }
})";

GLuint Compile(GLenum type, const char *source)
{
    GLuint shader = glCreateShader(type);
    glShaderSource(shader, 1, &source, nullptr);
    glCompileShader(shader);
    GLint ok = 0;
    glGetShaderiv(shader, GL_COMPILE_STATUS, &ok);
    if (ok) return shader;
    glDeleteShader(shader);
    return 0;
}

struct Frame {
    std::array<float, 12> uniforms{};
    int tabsWidth = 0;
    int tabsHeight = 0;
    std::vector<uint8_t> tabs;
    int width = 0;
    int height = 0;
    bool bgra = false;
    bool clear = false;
    std::vector<uint8_t> pixels;
};

class Lens {
public:
    explicit Lens(uint64_t id) : id_(id) {}
    ~Lens()
    {
        // The display is shared with ArkUI. Only destroy this component's resources.
        if (surface_) eglDestroySurface(display_, surface_);
        if (context_) eglDestroyContext(display_, context_);
        if (window_) OH_NativeWindow_DestroyNativeWindow(window_);
    }

    bool Draw(const Frame &frame)
    {
        if (!context_ && !Init()) return false;
        if (!eglMakeCurrent(display_, surface_, surface_, context_)) return false;
        bool ok = Paint(frame);
        eglMakeCurrent(display_, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
        return ok;
    }

    std::atomic<bool> busy{false};

private:
    bool Init()
    {
        if (OH_NativeWindow_CreateNativeWindowFromSurfaceId(id_, &window_) != 0 || !window_) return false;
        display_ = eglGetDisplay(EGL_DEFAULT_DISPLAY);
        if (!display_ || !eglInitialize(display_, nullptr, nullptr)) return false;
        const EGLint attrs[] = {EGL_SURFACE_TYPE, EGL_WINDOW_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT,
            EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8, EGL_NONE};
        EGLConfig config = nullptr;
        EGLint count = 0;
        if (!eglChooseConfig(display_, attrs, &config, 1, &count) || !count) return false;
        surface_ = eglCreateWindowSurface(display_, config, reinterpret_cast<EGLNativeWindowType>(window_), nullptr);
        if (!surface_) return false;
        const EGLint version[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
        context_ = eglCreateContext(display_, config, EGL_NO_CONTEXT, version);
        return context_ != EGL_NO_CONTEXT;
    }

    bool Paint(const Frame &frame)
    {
        if (frame.clear) {
            // Drop the captured page while retaining the linked shader for the next press.
            for (int i = 0; i < 2; ++i) {
                glActiveTexture(GL_TEXTURE0 + i);
                glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 1, 1, 0, GL_RGBA, GL_UNSIGNED_BYTE, nullptr);
            }
            glClearColor(0, 0, 0, 0);
            glClear(GL_COLOR_BUFFER_BIT);
            return glGetError() == GL_NO_ERROR && eglSwapBuffers(display_, surface_);
        }
        if (!program_) {
            GLuint vs = Compile(GL_VERTEX_SHADER, VERTEX);
            GLuint fs = Compile(GL_FRAGMENT_SHADER, FRAGMENT);
            if (!vs || !fs) return false;
            program_ = glCreateProgram();
            glAttachShader(program_, vs);
            glAttachShader(program_, fs);
            glLinkProgram(program_);
            glDeleteShader(vs);
            glDeleteShader(fs);
            GLint linked = 0;
            glGetProgramiv(program_, GL_LINK_STATUS, &linked);
            if (!linked) return false;
            glUseProgram(program_);
            glUniform1i(glGetUniformLocation(program_, "tabs"), 1);
            glGenTextures(2, textures_);
            for (int i = 0; i < 2; ++i) {
                glActiveTexture(GL_TEXTURE0 + i);
                glBindTexture(GL_TEXTURE_2D, textures_[i]);
                glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
                glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
                glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
                glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
            }
        }
        if (!frame.pixels.empty()) {
            // Tabs can supply the only visible detail on an otherwise empty page.
            auto hasCoverage = [](const std::vector<uint8_t> &layer) {
                for (size_t i = 3; i < layer.size(); i += 4) {
                    if (layer[i] != 0) return true;
                }
                return false;
            };
            if (!hasCoverage(frame.pixels) && !hasCoverage(frame.tabs)) return false;
            glActiveTexture(GL_TEXTURE1);
            glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, frame.tabsWidth, frame.tabsHeight, 0, GL_RGBA,
                         GL_UNSIGNED_BYTE, frame.tabs.data());
            glActiveTexture(GL_TEXTURE0);
            glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, frame.width, frame.height, 0, GL_RGBA,
                         GL_UNSIGNED_BYTE, frame.pixels.data());
            glUniform1i(glGetUniformLocation(program_, "bgra"), frame.bgra);
        }
        EGLint width = 0, height = 0;
        eglQuerySurface(display_, surface_, EGL_WIDTH, &width);
        eglQuerySurface(display_, surface_, EGL_HEIGHT, &height);
        if (width <= 0 || height <= 0) return false;
        glViewport(0, 0, width, height);
        glUniform4fv(glGetUniformLocation(program_, "rect"), 1, frame.uniforms.data());
        glUniform4fv(glGetUniformLocation(program_, "optics"), 1, frame.uniforms.data() + 4);
        glUniform4fv(glGetUniformLocation(program_, "panel"), 1, frame.uniforms.data() + 8);
        glDrawArrays(GL_TRIANGLES, 0, 3);
        return glGetError() == GL_NO_ERROR && eglSwapBuffers(display_, surface_);
    }

    uint64_t id_;
    OHNativeWindow *window_ = nullptr;
    EGLDisplay display_ = EGL_NO_DISPLAY;
    EGLSurface surface_ = EGL_NO_SURFACE;
    EGLContext context_ = EGL_NO_CONTEXT;
    GLuint program_ = 0;
    GLuint textures_[2] = {};
};

constexpr napi_type_tag LENS_TAG{0x4d5953444f434b01ULL, 0x6c656e7375726631ULL};
using Handle = std::shared_ptr<Lens>;
struct Work {
    Handle lens;
    Frame frame;
    napi_async_work task = nullptr;
    napi_deferred deferred = nullptr;
    bool ok = false;
};

napi_value Create(napi_env env, napi_callback_info info)
{
    napi_value arg = nullptr, object = nullptr;
    size_t argc = 1, length = 0;
    char id[32] = {};
    uint64_t value = 0;
    if (napi_get_cb_info(env, info, &argc, &arg, nullptr, nullptr) != napi_ok || argc != 1 ||
        napi_get_value_string_utf8(env, arg, id, sizeof(id), &length) != napi_ok ||
        std::from_chars(id, id + length, value).ptr != id + length || !value) return nullptr;
    auto handle = std::make_unique<Handle>(std::make_shared<Lens>(value));
    if (napi_create_object(env, &object) != napi_ok ||
        napi_type_tag_object(env, object, &LENS_TAG) != napi_ok ||
        napi_wrap(env, object, handle.get(), [](napi_env, void *p, void *) {
            delete static_cast<Handle *>(p);
        }, nullptr, nullptr) != napi_ok) return nullptr;
    handle.release();
    return object;
}

void Execute(napi_env, void *data)
{
    auto *work = static_cast<Work *>(data);
    work->ok = work->lens->Draw(work->frame);
    work->lens->busy = false;
    work->lens.reset();
}

void Complete(napi_env env, napi_status status, void *data)
{
    std::unique_ptr<Work> work(static_cast<Work *>(data));
    napi_value answer = nullptr;
    napi_get_boolean(env, status == napi_ok && work->ok, &answer);
    napi_resolve_deferred(env, work->deferred, answer);
    napi_delete_async_work(env, work->task);
}

bool ReadFrame(napi_env env, napi_value *args, Frame &frame)
{
    uint32_t count = 0;
    if (napi_get_array_length(env, args[1], &count) != napi_ok || count != frame.uniforms.size()) return false;
    for (uint32_t i = 0; i < count; ++i) {
        napi_value item = nullptr;
        double v = 0;
        if (napi_get_element(env, args[1], i, &item) != napi_ok ||
            napi_get_value_double(env, item, &v) != napi_ok || !std::isfinite(v) || std::abs(v) > 32768) return false;
        frame.uniforms[i] = static_cast<float>(v);
    }
    if (frame.uniforms[2] <= 0 || frame.uniforms[3] <= 0 ||
        frame.uniforms[4] <= 0 || frame.uniforms[7] <= 0 || frame.uniforms[9] <= 0 ||
        frame.uniforms[10] <= 0 || frame.uniforms[11] <= 0) return false;
    if (napi_get_value_bool(env, args[5], &frame.bgra) != napi_ok) return false;
    auto readLayer = [&](int index, int &width, int &height, std::vector<uint8_t> &layer) {
        if (napi_get_value_int32(env, args[index + 1], &width) != napi_ok ||
            napi_get_value_int32(env, args[index + 2], &height) != napi_ok) return false;
        if (!width && !height) return true;
        if (width <= 0 || height <= 0 || width > 8192 || height > 2048 || width * height > 4194304) return false;
        void *pixels = nullptr;
        size_t length = 0;
        if (napi_get_arraybuffer_info(env, args[index], &pixels, &length) != napi_ok ||
            !pixels || length != static_cast<size_t>(width) * height * 4) return false;
        auto *bytes = static_cast<uint8_t *>(pixels);
        layer.assign(bytes, bytes + length);
        return true;
    };
    return readLayer(2, frame.width, frame.height, frame.pixels) &&
           readLayer(6, frame.tabsWidth, frame.tabsHeight, frame.tabs) &&
           frame.pixels.empty() == frame.tabs.empty();
}

Handle *GetHandle(napi_env env, napi_value value)
{
    void *ptr = nullptr;
    bool matches = false;
    if (napi_check_object_type_tag(env, value, &LENS_TAG, &matches) != napi_ok || !matches ||
        napi_unwrap(env, value, &ptr) != napi_ok) return nullptr;
    return static_cast<Handle *>(ptr);
}

napi_value Release(napi_env env, napi_callback_info info)
{
    size_t argc = 1;
    napi_value arg = nullptr;
    if (napi_get_cb_info(env, info, &argc, &arg, nullptr, nullptr) == napi_ok && argc == 1) {
        if (auto *handle = GetHandle(env, arg)) handle->reset();
    }
    return nullptr;
}

napi_value Draw(napi_env env, napi_callback_info info)
{
    size_t argc = 9;
    napi_value args[9] = {}, name = nullptr, promise = nullptr;
    if (napi_get_cb_info(env, info, &argc, args, nullptr, nullptr) != napi_ok ||
        (argc != 1 && argc != 9)) return nullptr;
    auto *ptr = GetHandle(env, args[0]);
    if (!ptr || !*ptr) return nullptr;
    Handle &handle = *ptr;
    auto work = std::make_unique<Work>();
    work->frame.clear = argc == 1;
    if ((!work->frame.clear && !ReadFrame(env, args, work->frame)) || handle->busy.exchange(true)) return nullptr;
    work->lens = handle;
    if (napi_create_promise(env, &work->deferred, &promise) != napi_ok ||
        napi_create_string_utf8(env, "dockGlass", NAPI_AUTO_LENGTH, &name) != napi_ok ||
        napi_create_async_work(env, nullptr, name, Execute, Complete, work.get(), &work->task) != napi_ok ||
        napi_queue_async_work(env, work->task) != napi_ok) {
        handle->busy = false;
        if (work->task) napi_delete_async_work(env, work->task);
        napi_throw_error(env, nullptr, "Unable to queue glass frame");
        return nullptr;
    }
    work.release();
    return promise;
}
} // namespace

void RegisterDockGlass(napi_env env, napi_value exports)
{
    napi_property_descriptor methods[] = {
        {"createDockLens", nullptr, Create, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"drawDockLens", nullptr, Draw, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"clearDockLens", nullptr, Draw, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"releaseDockLens", nullptr, Release, nullptr, nullptr, nullptr, napi_default, nullptr}
    };
    napi_define_properties(env, exports, sizeof(methods) / sizeof(methods[0]), methods);
}
