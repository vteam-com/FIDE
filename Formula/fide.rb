class Fide < Formula
  desc "Flutter IDE with local quality analysis and AI"
  homepage "https://github.com/vteam-com/FIDE"
  url "https://github.com/vteam-com/FIDE/releases/download/v1.10.1/FIDE-linux.tar.gz"
  version "1.10.1"
  sha256 "f3db1fb1e61ed0ff83d6b6319e6423e2e19564d135e1d2de2b1e5942ddf3373e"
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
