{
  qtbase,
  intervalMs ? 6,
}:
assert builtins.isInt intervalMs && intervalMs >= 1 && intervalMs <= 16;
qtbase.overrideAttrs (old: {
  postPatch = (old.postPatch or "") + ''
    substituteInPlace src/corelib/animation/qabstractanimation.cpp \
      --replace-fail "#define DEFAULT_TIMER_INTERVAL 16" "#define DEFAULT_TIMER_INTERVAL ${toString intervalMs}"
  '';
})
