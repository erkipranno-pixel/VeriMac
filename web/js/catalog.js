// Generated from the Swift code by Tests/VeriMacSharedTests/WebReaderDataTests.swift. Don't edit by hand:
// run VERIMAC_UPDATE_WEB=1 ./scripts/test.sh --filter WebReaderData
export const catalog = {
  "checkCoverageURL" : "https://checkcoverage.apple.com",
  "checklist" : [
    {
      "detail" : "Setup didn't ask for the previous owner's Apple ID and showed no Remote Management screen.",
      "id" : "setup",
      "title" : "Erased and set up in front of you"
    },
    {
      "detail" : "",
      "id" : "serial",
      "title" : "Serial number matches"
    },
    {
      "detail" : "Enter the serial at checkcoverage.apple.com: the model must match this Mac.",
      "id" : "coverage",
      "title" : "Apple shows the same model"
    },
    {
      "detail" : "",
      "id" : "ports",
      "title" : "Every USB-C port works"
    },
    {
      "detail" : "Type every key in Notes, including the top row and Touch ID if it has one.",
      "id" : "keyboard",
      "title" : "Every key works"
    },
    {
      "detail" : "Click in each corner and try scrolling.",
      "id" : "trackpad",
      "title" : "Trackpad works"
    },
    {
      "detail" : "No dead pixels, marks or uneven light on a white and on a black screen.",
      "id" : "display",
      "title" : "Screen is clean"
    },
    {
      "detail" : "Play music, then record a voice memo and play it back.",
      "id" : "sound",
      "title" : "Speakers and microphone work"
    },
    {
      "detail" : "Open Photo Booth.",
      "id" : "camera",
      "title" : "Camera works"
    },
    {
      "detail" : "With the charger plugged in, the battery icon shows it charging.",
      "id" : "charging",
      "title" : "It charges"
    },
    {
      "detail" : "No dents, bends, missing screws or liquid marks.",
      "id" : "body",
      "title" : "No damage"
    }
  ],
  "checklistWording" : {
    "portsNone" : "The port test ran but found none. Try again with a cable that carries data.",
    "portsNotTested" : "Not tested. On the Mac, click Test USB ports and plug your phone into each port.",
    "portsOne" : "The Mac's port test found 1 working port. Make sure that's every port the Mac has.",
    "portsSome" : "The Mac's port test found {count} working ports. Make sure that's every port the Mac has.",
    "serialKnown" : "Compare {serial} with the sticker under the case and on the box.",
    "serialUnknown" : "Compare the serial in Apple menu › About This Mac with the sticker under the case and on the box."
  },
  "checks" : [
    {
      "about" : "Signs of a PC made to look like a Mac (a \"Hackintosh\") or of a virtual machine.",
      "action" : "A problem here means it isn't a genuine Mac: walk away. If it couldn't be verified, check the model and serial at checkcoverage.apple.com.",
      "id" : "hardware.genuine",
      "title" : "Real Apple hardware"
    },
    {
      "about" : "The model and serial number the Mac reports.",
      "action" : "Compare the serial with the sticker under the case and on the box, then check it at checkcoverage.apple.com: the model must match.",
      "id" : "hardware.identity",
      "title" : "Model and serial number"
    },
    {
      "about" : "Whether the Mac is locked to someone's Apple ID through Find My.",
      "action" : "The seller must turn off Find My and sign out before you pay. A locked Mac can't be erased and set up as yours.",
      "id" : "ownership.activationLock",
      "title" : "Activation Lock (iCloud lock)"
    },
    {
      "about" : "Whether a company or school manages the Mac.",
      "action" : "A managed Mac can be locked or wiped by its organization. Don't buy it unless the organization releases it.",
      "id" : "ownership.mdm",
      "title" : "Company management (MDM)"
    },
    {
      "about" : "Whether Apple says an organization owns the Mac, even if it isn't managed yet.",
      "action" : "If an organization is named, it can take control the next time the Mac is set up: walk away. If it couldn't be checked, click Full scan on the Mac.",
      "id" : "ownership.organizationClaim",
      "title" : "Claimed by an organization"
    },
    {
      "about" : "Which Apple ID is signed in on the Mac's user account.",
      "action" : "If it's the seller's, they must sign out. Best: have them erase the Mac and set it up in front of you.",
      "id" : "ownership.appleID",
      "title" : "Apple ID on this user account"
    },
    {
      "about" : "Hidden or extra user accounts.",
      "action" : "Ask the seller about extra accounts. A hidden account is a red flag: have the Mac erased before you pay.",
      "id" : "ownership.accounts",
      "title" : "User accounts"
    },
    {
      "about" : "Profiles that can control settings or hand the Mac to an organization.",
      "action" : "Ask the seller to remove them, or erase the Mac. A management (MDM) profile is a red flag.",
      "id" : "control.profiles",
      "title" : "Configuration profiles"
    },
    {
      "about" : "Remote-control and management software running, and sharing turned on.",
      "action" : "Someone else may be able to see or control the Mac. Have it erased and set up in front of you.",
      "id" : "control.remoteAccess",
      "title" : "Remote access"
    },
    {
      "about" : "Software set to start automatically in the background.",
      "action" : "Often harmless, but a freshly erased Mac has none. Ask what they are, or have the Mac erased.",
      "id" : "control.backgroundItems",
      "title" : "Background services"
    },
    {
      "about" : "The protection that stops changes to macOS itself.",
      "action" : "If it's off, macOS may have been tampered with. Have the Mac erased and macOS reinstalled.",
      "id" : "security.sip",
      "title" : "System Integrity Protection"
    },
    {
      "about" : "Whether macOS's system files are sealed and unmodified.",
      "action" : "Unsealed system files mean macOS was modified. Have macOS reinstalled before you pay.",
      "id" : "security.sealedSystem",
      "title" : "Sealed system files"
    },
    {
      "about" : "The check that blocks apps from unknown developers.",
      "action" : "Turning it off is risky but not a sign of fraud. Ask why, or have the Mac erased.",
      "id" : "security.gatekeeper",
      "title" : "Gatekeeper (app safety check)"
    },
    {
      "about" : "A password on Intel Macs that blocks erasing and reinstalling.",
      "action" : "The seller must remove it before you pay, or you can't reinstall macOS. If it couldn't be checked, click Full scan on the Mac.",
      "id" : "security.firmwarePassword",
      "title" : "Firmware password"
    },
    {
      "about" : "Battery wear: charge cycles, capacity and condition.",
      "action" : "A worn battery isn't fraud, but replacing it costs money: allow for it in the price.",
      "id" : "hardware.battery",
      "title" : "Battery"
    }
  ],
  "formatVersion" : 1,
  "statuses" : [
    {
      "code" : "p",
      "heading" : "Problems"
    },
    {
      "code" : "a",
      "heading" : "Needs attention"
    },
    {
      "code" : "u",
      "heading" : "Couldn't verify: check by hand"
    },
    {
      "code" : "g",
      "heading" : "Good"
    }
  ],
  "unknownCheck" : {
    "about" : "A check this version of VeriMac doesn't know yet.",
    "action" : "See the report on the Mac for details."
  },
  "verdicts" : {
    "checkItems" : {
      "headline" : "CHECK THE ITEMS BELOW before you pay.",
      "status" : "a"
    },
    "noRedFlags" : {
      "headline" : "No red flags found. This is not a guarantee: finish the manual checks below.",
      "status" : "g"
    },
    "redFlags" : {
      "headline" : "RED FLAGS FOUND. Don't pay until they're resolved.",
      "status" : "p"
    }
  }
};
