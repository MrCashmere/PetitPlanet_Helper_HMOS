#include <napi/native_api.h>
void RegisterDockGlass(napi_env env, napi_value exports);

static napi_value Init(napi_env env, napi_value exports)
{
    RegisterDockGlass(env, exports);
    return exports;
}

NAPI_MODULE(entry, Init)
