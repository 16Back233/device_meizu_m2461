/*
 * seedump: talk to a Secure Element HAL instance directly and dump the
 * ES10c GetEID / GetProfilesInfo exchange with the ISD-R.
 *
 * Usage: seedump [SIM2|SIM1|eSE1]
 */

#include <aidl/android/hardware/secure_element/BnSecureElementCallback.h>
#include <aidl/android/hardware/secure_element/ISecureElement.h>
#include <android/binder_manager.h>
#include <android/binder_process.h>

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

using aidl::android::hardware::secure_element::BnSecureElementCallback;
using aidl::android::hardware::secure_element::ISecureElement;
using aidl::android::hardware::secure_element::LogicalChannelResponse;
using ndk::ScopedAStatus;
using ndk::SharedRefBase;
using ndk::SpAIBinder;

static const uint8_t kIsdrAid[] = {0xA0, 0x00, 0x00, 0x05, 0x59, 0x10, 0x10,
                                   0xFF, 0xFF, 0xFF, 0xFF, 0x89, 0x00, 0x00,
                                   0x01, 0x00};

class Cb : public BnSecureElementCallback {
  public:
    ScopedAStatus onStateChange(bool state, const std::string& reason) override {
        printf("[cb] onStateChange state=%d reason=%s\n", state ? 1 : 0,
               reason.c_str());
        return ScopedAStatus::ok();
    }
};

static void dump(const char* tag, const std::vector<uint8_t>& v) {
    printf("%s (%zu):", tag, v.size());
    for (uint8_t b : v) printf(" %02X", b);
    printf("\n");
    fflush(stdout);
}

static void dump_cmd(const std::vector<uint8_t>& v) {
    printf("TX:");
    for (uint8_t b : v) printf(" %02X", b);
    printf("\n");
    fflush(stdout);
}

static std::vector<uint8_t> xmit(const std::shared_ptr<ISecureElement>& se,
                                 uint8_t ch, const std::vector<uint8_t>& cmd,
                                 const char* label) {
    std::vector<uint8_t> rsp;
    std::vector<uint8_t> all;
    printf("--- %s\n", label);
    dump_cmd(cmd);
    auto st = se->transmit(cmd, &rsp);
    if (!st.isOk()) {
        printf("RX error: %s\n", st.getDescription().c_str());
        fflush(stdout);
        return all;
    }
    dump("RX", rsp);
    int guard = 0;
    while (rsp.size() >= 2 && rsp[rsp.size() - 2] == 0x61 && guard++ < 32) {
        all.insert(all.end(), rsp.begin(), rsp.end() - 2);
        uint8_t le = rsp[rsp.size() - 1];
        std::vector<uint8_t> getr = {static_cast<uint8_t>(0x80 | ch), 0xC0, 0x00,
                                     0x00, le};
        rsp.clear();
        dump_cmd(getr);
        st = se->transmit(getr, &rsp);
        if (!st.isOk()) {
            printf("RX(GET RESPONSE) error: %s\n", st.getDescription().c_str());
            break;
        }
        dump("RX", rsp);
    }
    all.insert(all.end(), rsp.begin(), rsp.end());
    dump("=> accumulated", all);
    return all;
}

int main(int argc, char** argv) {
    const char* inst = (argc > 1) ? argv[1] : "SIM2";
    std::string name =
            std::string("android.hardware.secure_element.ISecureElement/") + inst;

    SpAIBinder binder(AServiceManager_waitForService(name.c_str()));
    if (binder.get() == nullptr) {
        printf("cannot find service %s\n", name.c_str());
        return 1;
    }
    auto se = ISecureElement::fromBinder(binder);
    if (se == nullptr) {
        printf("cannot wrap service %s\n", name.c_str());
        return 1;
    }
    printf("service %s ok\n", name.c_str());

    bool present = false;
    auto st = se->isCardPresent(&present);
    printf("isCardPresent (pre-init): %s present=%d\n",
           st.isOk() ? "ok" : st.getDescription().c_str(), present ? 1 : 0);

    if (!st.isOk()) {
        auto cb = SharedRefBase::make<Cb>();
        st = se->init(cb);
        printf("init: %s\n", st.isOk() ? "ok" : st.getDescription().c_str());
    }

    std::vector<uint8_t> atr;
    st = se->getAtr(&atr);
    printf("getAtr: %s\n", st.isOk() ? "ok" : st.getDescription().c_str());
    if (st.isOk()) dump("ATR", atr);

    std::vector<uint8_t> aid(std::begin(kIsdrAid), std::end(kIsdrAid));
    LogicalChannelResponse lcr;
    st = se->openLogicalChannel(aid, 0x00, &lcr);
    if (!st.isOk()) {
        printf("openLogicalChannel(ISD-R) failed: %s\n",
               st.getDescription().c_str());
        // Fall back to basic channel.
        std::vector<uint8_t> sel;
        st = se->openBasicChannel(aid, 0x00, &sel);
        printf("openBasicChannel(ISD-R): %s\n",
               st.isOk() ? "ok" : st.getDescription().c_str());
        if (st.isOk()) {
            dump("SELECT resp", sel);
            std::vector<uint8_t> getprof = {0x80, 0xE2, 0x91, 0x00, 0x03,
                                            0xBF, 0x2D, 0x00};
            xmit(se, 0, getprof, "GetProfilesInfo (basic ch, BF2D 00)");
        }
        return 0;
    }

    uint8_t ch = static_cast<uint8_t>(lcr.channelNumber);
    printf("logical channel = %u\n", ch);
    dump("SELECT resp", lcr.selectResponse);

    // GetEID: BF3E 03 5C 01 5A
    {
        std::vector<uint8_t> data = {0xBF, 0x3E, 0x03, 0x5C, 0x01, 0x5A};
        std::vector<uint8_t> cmd = {static_cast<uint8_t>(0x80 | ch), 0xE2, 0x91,
                                    0x00, static_cast<uint8_t>(data.size())};
        cmd.insert(cmd.end(), data.begin(), data.end());
        xmit(se, ch, cmd, "GetEID (BF3E 03 5C 01 5A)");
    }

    // GetProfilesInfo, no tag list: BF2D 00 (default ProfileInfo set)
    {
        std::vector<uint8_t> data = {0xBF, 0x2D, 0x00};
        std::vector<uint8_t> cmd = {static_cast<uint8_t>(0x80 | ch), 0xE2, 0x91,
                                    0x00, static_cast<uint8_t>(data.size())};
        cmd.insert(cmd.end(), data.begin(), data.end());
        xmit(se, ch, cmd, "GetProfilesInfo (BF2D 00)");
    }

    // GetProfilesInfo with explicit tag list: BF2D 06 5C 04 5A 4F 9F 70
    {
        std::vector<uint8_t> data = {0xBF, 0x2D, 0x06, 0x5C,
                                     0x04, 0x5A, 0x4F, 0x9F, 0x70};
        std::vector<uint8_t> cmd = {static_cast<uint8_t>(0x80 | ch), 0xE2, 0x91,
                                    0x00, static_cast<uint8_t>(data.size())};
        cmd.insert(cmd.end(), data.begin(), data.end());
        xmit(se, ch, cmd, "GetProfilesInfo (BF2D 06 5C 04 5A 4F 9F 70)");
    }

    // GetEuiccInfo2: BF22 00
    {
        std::vector<uint8_t> data = {0xBF, 0x22, 0x00};
        std::vector<uint8_t> cmd = {static_cast<uint8_t>(0x80 | ch), 0xE2, 0x91,
                                    0x00, static_cast<uint8_t>(data.size())};
        cmd.insert(cmd.end(), data.begin(), data.end());
        xmit(se, ch, cmd, "GetEuiccInfo2 (BF22 00)");
    }

    st = se->closeChannel(static_cast<int8_t>(ch));
    printf("closeChannel(%u): %s\n", ch,
           st.isOk() ? "ok" : st.getDescription().c_str());
    return 0;
}
