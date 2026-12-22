class Fide < Formula
  desc "Flutter IDE with local quality analysis and AI"
  homepage "https://github.com/vteam-com/FIDE"
  url "https://github.com/vteam-com/FIDE/releases/download/v1.9.0/FIDE-linux.tar.gz"
  version "1.9.0"
  sha256 "f4e71aa21c9cb2d812c2328dcd16b040309e3ff76ca9c80f1f61aa546bbd9727"
  license "MIT"

  depends_on :linux

  def install
    libexec.install Dir["bundle/*"]
    bin.install_symlink libexec/"fide"
  end

  test do
    assert_path_exists bin/"fide"
    assert_match version.to_s,
      (libexec/"data/flutter_assets/version.json").read
  end
end
