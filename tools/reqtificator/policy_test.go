package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestPolicyReadsAndFingerprintsInstalledLua(t *testing.T) {
	root := t.TempDir()
	directory := filepath.Join(root, "scripts", "Requiem")
	if err := os.MkdirAll(directory, 0755); err != nil {
		t.Fatal(err)
	}
	policy := filepath.Join(directory, "reqtificator_policy.lua")
	balance := filepath.Join(directory, "balance_config.lua")
	if err := os.WriteFile(policy, []byte("local c=require('scripts.Requiem.balance_config'); return {build=function()return {observed=c.number}end}"), 0644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(balance, []byte("return {number=73}"), 0644); err != nil {
		t.Fatal(err)
	}
	first, err := evaluatePolicy(root, map[string]any{})
	if err != nil {
		t.Fatal(err)
	}
	hashes := object(first["policySourceHashes"])
	if len(hashes) != 2 || textValue(hashes[policy]) == "" || textValue(hashes[balance]) == "" {
		t.Fatalf("required installed Lua inputs were not captured: %v", hashes)
	}
	if first["observed"] != float64(73) {
		t.Fatal("installed balance was not evaluated")
	}
	if err := os.WriteFile(balance, []byte("return {number=91}"), 0644); err != nil {
		t.Fatal(err)
	}
	second, err := evaluatePolicy(root, map[string]any{})
	if err != nil {
		t.Fatal(err)
	}
	if second["observed"] != float64(91) || object(second["policySourceHashes"])[balance] == hashes[balance] {
		t.Fatal("balance change was cached or absent from fingerprint")
	}
}
