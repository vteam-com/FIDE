class Fide < Formula
  desc "Flutter IDE with local quality analysis and AI"
  homepage "https://github.com/vteam-com/FIDE"
  url "https://github.com/vteam-com/FIDE/releases/download/v1.9.5/FIDE-linux.tar.gz"
  version "1.9.5"
  sha256 "257cb2a965d07ba1dae614d1e3c6aaabb816e95069673abbb0712330f0d4b542"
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
