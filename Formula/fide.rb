class Fide < Formula
  desc "Flutter IDE with local quality analysis and AI"
  homepage "https://github.com/vteam-com/FIDE"
  url "https://github.com/vteam-com/FIDE/releases/download/v1.9.4/FIDE-linux.tar.gz"
  version "1.9.4"
  sha256 "a16d71b135900a99ce19916c69c0c87dc21f91feb7b987ea53e9eb77d58252d3"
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
