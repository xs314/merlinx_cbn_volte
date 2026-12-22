import java.lang.reflect.Method;
import java.util.Arrays;

/** Android 13 on merlinx. No SIM identifier, number or message content is read. */
public final class Cbn {
    static final String PHONE = "com.android.internal.telephony.ITelephony";
    static final String SUB = "com.android.internal.telephony.ISub";
    static final String IMS = "com.mediatek.ims.internal.IMtkImsService";
    static final int ID = 1;

    static Object call(String api, String service, String name, Object... args) throws Exception {
        Class<?> iface = Class.forName(api);
        Object handle = Class.forName("android.os.ServiceManager")
            .getMethod("getService", String.class).invoke(null, service);
        Object binder = Class.forName(api + "$Stub")
            .getMethod("asInterface", Class.forName("android.os.IBinder")).invoke(null, handle);
        if (binder == null) throw new IllegalStateException("service not ready");
        for (Method m : iface.getMethods()) {
            if (m.getName().equals(name) && m.getParameterCount() == args.length)
                return m.invoke(binder, args);
        }
        throw new NoSuchMethodException(name);
    }
    static String prop(String key) throws Exception {
        return (String) Class.forName("android.os.SystemProperties")
            .getMethod("get", String.class).invoke(null, key);
    }
    static boolean idle(int sub) throws Exception {
        return Integer.valueOf(0).equals(call(PHONE,"phone","getCallStateForSubscription",sub,null,null));
    }
    static boolean eligible(String sims, int[] active, int slot2, boolean clubEnabled,
                            boolean idle2, boolean clubDataOff, boolean roamingOff, boolean disconnected) {
        if ("46015,".equals(sims))
            return Arrays.equals(active,new int[]{1}) && !clubEnabled && slot2 == -1;
        return "46015,45400".equals(sims) && Arrays.equals(active,new int[]{1,4})
            && slot2 == 1 && clubEnabled && idle2 && clubDataOff && roamingOff && disconnected;
    }
    static boolean safe() throws Exception {
        String sims = prop("gsm.sim.operator.numeric");
        boolean dual = "46015,45400".equals(sims);
        int[] active = (int[])call(SUB,"isub","getActiveSubIdList",false);
        int slot2 = (Integer)call(SUB,"isub","getSlotIndex",4);
        boolean enabled = (Boolean)call(SUB,"isub","isSubscriptionEnabled",4);
        if (!Integer.valueOf(0).equals(call(SUB,"isub","getSlotIndex",ID))
            || !Integer.valueOf(ID).equals(call(SUB,"isub","getDefaultDataSubId"))
            || !Long.valueOf(4096L).equals(call(PHONE,"phone","getAllowedNetworkTypesForReason",ID,0))
            || !idle(ID)) return false;
        return eligible(sims,active,slot2,enabled, dual && idle(4),
            dual && Boolean.FALSE.equals(call(PHONE,"phone","isDataEnabledForReason",4,0)),
            dual && Boolean.FALSE.equals(call(PHONE,"phone","isDataRoamingEnabled",4)),
            dual && Integer.valueOf(0).equals(call(PHONE,"phone","getDataStateForSubId",4)));
    }
    static boolean connected() throws Exception {
        return prop("gsm.operator.numeric").startsWith("46015,")
            && Boolean.TRUE.equals(call(PHONE,"phone","isDataEnabledForReason",ID,0))
            && Integer.valueOf(2).equals(call(PHONE,"phone","getDataStateForSubId",ID));
    }
    static int status() throws Exception {
        boolean reg = (Boolean)call(PHONE,"phone","isImsRegistered",ID);
        boolean voice = (Boolean)call(PHONE,"phone","isAvailable",ID,1,0);
        boolean sms = (Boolean)call(PHONE,"phone","isAvailable",ID,8,0);
        System.out.println("IMS=" + reg + "  LTE voice=" + voice + "  SMS=" + sms);
        if (reg && voice && sms) return 0;
        return (reg || voice || sms) ? 11 : 10;
    }
    static int run(String op) throws Exception {
        if (!safe()) return 12;
        if ("check".equals(op)) return status();
        boolean enable = "enable".equals(op);
        if (!enable && !"rollback".equals(op)) return 13;
        if (enable && (status() != 10 || !connected()))
            return 12;
        Object cfg = call(IMS,"mtkIms","getConfigInterfaceEx",0);
        Method set = Class.forName("com.mediatek.ims.internal.IMtkImsConfig")
            .getMethod("setFeatureValue", int.class, int.class, int.class,
                Class.forName("com.android.ims.ImsConfigListener"));
        if (!(enable ? "0" : "1").equals(prop("persist.vendor.mtk_dynamic_ims_switch"))
                || !safe() || (enable && !connected())) return 12;
        set.invoke(cfg,0,13,enable ? 1 : 0,null);
        return 0;
    }
    public static void main(String[] args) {
        try { System.exit(run(args[0])); }
        catch (Exception | LinkageError e) {
            System.err.println("Telephony check failed: " + e.getClass().getSimpleName());
            System.exit(13);
        }
    }
}
