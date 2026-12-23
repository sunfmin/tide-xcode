///|
test "the processes at work in a project are those started in it or naming it, never the asker's own line" {
  let ps =
    #|    1     0 /sbin/launchd
    #|   10     1 /bin/zsh
    #|   11    10 sh -c cd /t/acqua && tide-xcode clean /t/acqua
    #|   12    11 tide-xcode clean /t/acqua
    #|   20     1 tide-xcode webdriver --package /t/acqua --product AcquaScenes
    #|   21     1 swift build --package-path /t/acqua-hold
    #|   22     1 swift-frontend -c Model.swift
    #|   23     1 swiftc /private/t/acqua/Sources/A.swift
    #|   24     1 less /t/acquarium/notes
    #|   25     1 /Applications/Xcode.app/Contents/Developer/usr/bin/ibtoold --sending-client-environment
    #|   26     1 /Users/me/homebrew/bin/simhangar reap --after 601
    #|   27     1 /Users/me/homebrew/bin/simhangar lease --device iPad
    #|   28     1 simhangar reap --after 601
    #|   29     1 crop reap
  let cwds =
    #|p10
    #|fcwd
    #|n/t/acqua
    #|p21
    #|fcwd
    #|n/t/acqua-hold
    #|p22
    #|fcwd
    #|n/private/t/acqua/Sources
    #|p25
    #|fcwd
    #|n/t/acqua
    #|p26
    #|fcwd
    #|n/t/acqua
    #|p27
    #|fcwd
    #|n/t/acqua
    #|p28
    #|fcwd
    #|n/t/acqua
    #|p29
    #|fcwd
    #|n/t/acqua
  assert_eq(
    @project.at_work(ps, cwds, dirs=["/t/acqua", "/private/t/acqua"], asker=12),
    [
      "20 `tide-xcode webdriver --package /t/acqua --product AcquaScenes`", "22 `swift-frontend -c Model.swift`",
      "23 `swiftc /private/t/acqua/Sources/A.swift`", "27 `/Users/me/homebrew/bin/simhangar lease --device iPad`",
      "29 `crop reap`",
    ],
  )
  assert_eq(@project.at_work(ps, cwds, dirs=["/t/krog"], asker=12), [])
}
