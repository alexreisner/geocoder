# encoding: utf-8
require 'test_helper'
require 'open3'
require 'rbconfig'

# Other tests load ActiveSupport, so these are run in a process of their own.
class WithoutActiveSupportTest < GeocoderTestCase

  def test_amap
    assert_passes_alone "amap"
  end

  def test_twogis
    assert_passes_alone "twogis", "--name=/address|hydro/"
  end

  private # ------------------------------------------------------------------

  def assert_passes_alone(lookup, *options)
    output, status = Open3.capture2e(RbConfig.ruby, "-Ilib", "-Itest", "test/unit/lookups/#{lookup}_test.rb", *options)
    assert status.success?, output
  end
end
