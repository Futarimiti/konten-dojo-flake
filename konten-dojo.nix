{
  stdenv,
  python3,
  bash,

  riichi,
  riichienv,
  modelWeight,

  pname ? "konten-dojo",
  version,
  src,
  autoOpen ? true,
}:
let
  pythonEnv = python3.withPackages (ps: [
    riichi
    riichienv
    ps.torch
    ps.numpy
    ps.fastapi
    ps.uvicorn
    ps.pydantic
  ]);
in
stdenv.mkDerivation {
  inherit pname version src;

  buildInputs = [
    pythonEnv
    bash
  ];

  installPhase = ''
    mkdir -p $out/bin $out/share/konten-dojo/weights
    cp -r ./* $out/share/konten-dojo/
    cp ${modelWeight} $out/share/konten-dojo/weights/s42-inference.pth

    cat > $out/bin/konten-dojo << EOF
    #!${bash}/bin/bash
    cd $out/share/konten-dojo
    exec ${pythonEnv}/bin/python server.py ${if autoOpen then "--open" else ""}
    EOF

    chmod +x $out/bin/konten-dojo
  '';
}
