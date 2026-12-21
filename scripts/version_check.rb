#!/usr/bin/env ruby
# frozen_string_literal: true

require 'yaml'

WARN_EXIT_CODE = 64
ROOT = File.expand_path('..', __dir__)
CONFIG = File.join(__dir__, 'version_checks.yml')

class CheckError < StandardError; end

def parse(mode, raw)
  case mode
  when 'number'
    raise CheckError, "'#{raw}' is not an integer" unless raw.match?(/\A\d+\z/)

    [raw.to_i]
  when 'semver'
    match = raw.match(/\Av?(\d+(?:\.\d+)*)/)
    raise CheckError, "'#{raw}' does not start with a dotted version" unless match

    match[1].split('.').map(&:to_i)
  else
    raise CheckError, "unknown mode '#{mode}'"
  end
end

def extract(check, side)
  spec = check.fetch(side)
  spec = { 'file' => spec } if spec.is_a?(String)
  relative = spec.fetch('file')
  path = File.join(ROOT, relative)
  raise CheckError, "#{relative} does not exist" unless File.file?(path)

  pattern = Regexp.new(spec.fetch('pattern') { check.fetch('pattern') })
  versions = File.read(path).scan(pattern).flatten
  raise CheckError, "#{relative}: expected exactly 1 match, found #{versions.size}" unless versions.size == 1

  [versions.first, relative]
end

errors = 0
warnings = 0

YAML.load_file(CONFIG).fetch('checks').each do |check|
  name = check.fetch('name')
  severity = check.fetch('severity', 'error')

  begin
    older, older_file = extract(check, 'older')
    newer, newer_file = extract(check, 'newer')
    mode = check.fetch('mode')
    ok = (parse(mode, older) <=> parse(mode, newer)) <= 0
  rescue CheckError, KeyError, RegexpError => e
    puts "ERROR  #{name}: #{e.message}"
    errors += 1
    next
  end

  if ok
    puts "ok     #{name}: #{older} (#{older_file}) <= #{newer} (#{newer_file})"
  else
    label = severity == 'warn' ? 'WARN ' : 'ERROR'
    puts "#{label}  #{name}: #{older} (#{older_file}) is ahead of #{newer} (#{newer_file})"
    severity == 'warn' ? warnings += 1 : errors += 1
  end
end

exit 1 if errors.positive?
exit WARN_EXIT_CODE if warnings.positive?
