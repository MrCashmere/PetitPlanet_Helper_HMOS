import ohos.UncompressEntrance;

/** 通过本机 SDK 解析 HAP 的资源表，输出桌面名称在各配置下的实际值。 */
class ReadAppLabels {
    public static void main(String[] args) throws Exception {
        int labelId = Integer.parseInt(args[1]);
        for (var item : UncompressEntrance.parseResource(args[0])) {
            if (item.id == labelId) {
                if (!"String".equals(item.type) || !"app_name".equals(item.name)) {
                    throw new IllegalStateException("桌面名称资源 ID 指向错误条目");
                }
                System.out.println(item.configClass + "\t" + item.value);
            }
        }
    }
}
