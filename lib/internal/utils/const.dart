// ignore_for_file: constant_identifier_names

import 'package:flutter/material.dart';

const unExistID = -1;

const allowedImageForwardLinks = [
  "i.postimg.cc",
  "i.meee.com.tw",
  //not supported. 302
  //"i.imgur.com",
  
];

const stickerDataLike = [0, 79, 54, 140, 62, 122, 104, 80, 141, 88, 85, 90];

final bbcodeRegexp = RegExp(r'\[/?[a-z]+(?:=[^\]]+)?\]');

final quoteBBcodeRegexp = RegExp(r'\[\/?quote\]');
final quoteBBcodeContentRegexp = RegExp(r'\[quote\](.*?)\[\/quote\]', multiLine: true, dotAll: true);

const notAnimeFilterTag = [
  "国产",
  "中国",
  "欧美",
  "美国",
  "MV",
  "PV"
];


/// SDK 3.13+ 写法示例
/// 以前需要 在 enum 内定义 final 与 const
/// 现在终于可以像kotlin一样直接在传参位置上定义了
enum WeekDay(
  final String dayText,
  final int dayIndex
){

  mon("一", 1),
  tues("二", 2),
  weds("三", 3),
  thur("四", 4),
  fri("五", 5),
  sat("六", 6),
  sun("日", 7);

}

enum StorageSize(
  final String suffix
){
  bytes("B"),
  kilobytes("KB"),
  megabytes("MB"),
  gigabytes("GB");

}

enum ViewType{
  listView(),
  gridView();

  const ViewType();

}

enum AbiType(
  final String abiName
){
  arm64("安卓64位"),
  armeabi("安卓32位"),
  windows("windows"),
  ios("iOS");

}

enum ScaleType(
  final double fontScale,
  final String sacleName
){

  min(0.85, "小"),
  less(0.9, "偏小"),
  medium(1.0, "中"),
  more(1.1, "偏大"),
  max(1.15, "大");

  
}

enum BBCodeTag(
  final String tagName
){
  b('加粗'),
  i('斜体'),
  u('下划线'),
  s('删除线'),
  quote('引用'),
  mask('遮罩'),
  code('代码'),

  ;

}

enum SeasonType(
  final String seasonText,
  final int month
){

  winter("冬", 1),
  spring("春", 4),
  summer("夏", 7),
  autumn("秋", 10);

}

enum AppThemeColor(
  final Color color
){
  ice(Color.fromARGB(255, 219, 251, 255)),
  macha(Color.fromARGB(255, 198, 228, 203)),
  sea(Color.fromARGB(255, 140, 205, 244)), //Primary: const Color.fromARGB(255, 140, 205, 244)
  ruby(Color.fromARGB(255, 255, 217, 217)),
  ;


}

const PaddingH6 = EdgeInsetsDirectional.symmetric(horizontal: 6);
const PaddingH12 = EdgeInsetsDirectional.symmetric(horizontal: 12);
const PaddingH16 = EdgeInsetsDirectional.symmetric(horizontal: 16);
const PaddingH24 = EdgeInsetsDirectional.symmetric(horizontal: 24);

const PaddingV6 = EdgeInsetsDirectional.symmetric(vertical: 6);
const PaddingV12 = EdgeInsetsDirectional.symmetric(vertical: 12);
const PaddingV16 = EdgeInsetsDirectional.symmetric(vertical: 16);
const PaddingV24 = EdgeInsetsDirectional.symmetric(vertical: 24);

const PaddingH6V16 = EdgeInsetsDirectional.symmetric(horizontal: 6, vertical: 16);
const PaddingH6V12 = EdgeInsetsDirectional.symmetric(horizontal: 6, vertical: 12);
const PaddingH12V6 = EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 6);
const PaddingH12V16 = EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 16);
const PaddingH16V12 = EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 12);
const PaddingH16V6 = EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 6);

const Padding6 = EdgeInsetsDirectional.all(6);
const Padding12 = EdgeInsetsDirectional.all(12);
const Padding16 = EdgeInsetsDirectional.all(16);
const Padding24 = EdgeInsetsDirectional.all(24);

